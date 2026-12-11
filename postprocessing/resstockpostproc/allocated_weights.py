import boto3
import datetime
import json
import logging
import numpy as np
from collections.abc import Callable, Iterator, Sequence
from functools import lru_cache, partial
from pathlib import Path
import polars as pl
import re
from resstockpostproc.utils import FsspecOutputDir, read_geospatial_lookup_file, setup_fsspec_filesystem
import s3fs
import zlib


from resstockpostproc.simulation_outputs import get_cached_simulation_outputs_for_upgrade
from resstockpostproc.represented_income import (
    COUNTY_INCOME_LIMITS_FILE,
    HOUSEHOLD_INCOME_FILE,
    TRUTH_DATA_PREFIX,
    add_represented_income,
    check_county_income_limits,
    check_household_income,
    check_represented_income_coverage,
)

logger = logging.getLogger(__name__)

# Default seed for the random building-to-geography allocation so that identical
# inputs produce identical publications. Pass seed=None for unseeded allocation.
DEFAULT_ALLOCATION_SEED = 42

# Fraction of catalogue rows allowed to go unallocated before the run is treated as broken
DEFAULT_NULL_BUILDING_THRESHOLD = 0.01

# Characteristics that define a pool of interchangeable buildings for an occupied household
ALLOCATION_KEYS = [
    "in.sampling_region_id",
    "in.tenure",
    "in.vacancy_status",
    "in.geometry_building_type_recs",
    "in.vintage",
    "in.heating_fuel",
    "in.federal_poverty_level",
]

# Keys a vacant row falls back to when its catalogue carries no heating fuel for it.
# Releasing the fuel makes the row draw across whatever fuels the sample's vacant buildings
# happen to carry, which is the pool's design mix rather than the stock's, so it applies
# only to the rows a catalogue has left null.
VACANT_ALLOCATION_KEYS = [key for key in ALLOCATION_KEYS if key != "in.heating_fuel"]

# Ladder of retries for catalogue rows whose shelf is empty. Each rung names the stage it
# records and the keys it releases from the join, so the row draws from a pool that has been
# widened over those characteristics. Vintage goes first because a building of the wrong
# vintage distorts the stock less than one of the wrong income bracket.
FALLBACK_LADDER = [
    ("matched_full", []),
    ("relaxed_vintage", ["in.vintage"]),
    ("relaxed_vintage_fpl", ["in.vintage", "in.federal_poverty_level"]),
]

# Stage recorded for rows the whole ladder failed to fill
UNMATCHED_STAGE = "unmatched"

# Every value the fallback_stage column can take, in ladder order
FALLBACK_STAGES = [stage for stage, _ in FALLBACK_LADDER] + [UNMATCHED_STAGE]

# Truth data (catalogue, sampling regions, CEC climate zone lookups) is downloaded
# from this bucket when not already present in the output directory. Environments
# without AWS credentials or internet access (e.g. HPC compute nodes) can pre-stage
# the files in the output directory instead; files found there are never re-downloaded.
TRUTH_DATA_BUCKET = "resstock-core"

# The catalogue is one row per US housing unit -- around 137 million of them, some 15 GB
# once it and its derived columns are in memory, and several times that again while a join
# is in flight. It is therefore never held whole: it is staged to one parquet partition per
# sampling region in a few streaming passes (see STAGING_ROWS_PER_PASS), and the allocation
# then runs a region at a time, so peak memory is set by the largest single region instead of
# by the whole country.
#
# Chunking this way is exact rather than an approximation. in.sampling_region_id is an
# allocation key, and FALLBACK_LADDER only ever releases vintage and federal poverty level,
# so no catalogue row can draw a building from outside its own sampling region however the
# work is divided up.
CATALOGUE_PARTITION_DIR = "cached_catalogue_by_sampling_region"
ALLOCATED_WEIGHTS_DIR = "cached_allocated_weights"

# Directory name for one region's partition, in both of the directories above
SAMPLING_REGION_PARTITION = "sampling_region"

# Written beside the staged catalogue partitions to record which catalogue and sampling region
# versions built them. A partition directory carries region ids, not the version they came
# from, so without this record a rerun with a different sampling_region_version would silently
# reuse partitions keyed by the other version's ids.
STAGING_RECORD = "_staging.json"

# The catalogue with its sampling regions assigned, written once beside the partitions so the
# partitioning passes read it instead of repeating the region joins, and deleted after staging.
# It sits directly in the partition directory, where the */*.parquet globs that find partitions
# never match it.
STAGING_ASSIGNED_FILE = "_catalogue_with_sampling_regions.parquet"

# Most catalogue rows one partitioning pass stages. pl.PartitionBy keeps a writer open for
# every partition in the pass, and each writer holds its rows until it has a full row group,
# which a region of a few hundred thousand rows may never reach. A single pass over all 200
# or so regions therefore ends up holding most of the catalogue (well over the 16 GB of a CI
# runner), where a pass limited to this many rows holds at most about this many.
STAGING_ROWS_PER_PASS = 10_000_000


def _polars_path(output_dir: FsspecOutputDir, *parts: str) -> str:
    """Join a path below the output directory into the form polars' scan/sink calls expect.

    Args:
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem
        parts: Path segments below the output directory

    Returns:
        The joined path, carrying the s3:// scheme when the output directory is on S3
    """

    path = "/".join([str(output_dir["fs_path"]).rstrip("/"), *(p.strip("/") for p in parts)])

    return f"s3://{path}" if isinstance(output_dir["fs"], s3fs.S3FileSystem) else path


def region_seed(seed: int | None, region_id: str) -> Sequence[int] | None:
    """Derive the seed for one sampling region's draws.

    Seeding per region, rather than running one generator across the whole catalogue, keeps a
    region's allocation independent of the order the regions happen to be processed in, so the
    same inputs reproduce the same allocation however the work is chunked. crc32 is used rather
    than hash() because it is stable across processes, platforms and python versions.

    Args:
        seed: The run's seed, or None for unseeded (non-reproducible) allocation
        region_id: The sampling region the draws are for

    Returns:
        A seed for np.random.default_rng, or None when seed is None
    """

    return None if seed is None else [seed, zlib.crc32(str(region_id).encode())]


def _download_truth_file(output_dir: FsspecOutputDir, dest_path: str, s3_key: str, file_desc: str) -> None:
    """Copy a truth-data file from S3 to the output filesystem, with an actionable error on failure.

    When the output directory is itself on S3 the file is copied server-side; otherwise it is
    downloaded to the local output directory.
    """
    src = f"s3://{TRUTH_DATA_BUCKET}/{s3_key}"
    logger.info(f"{file_desc} not found in output directory, copying from {src}")
    try:
        if isinstance(output_dir["fs"], s3fs.S3FileSystem):
            output_dir["fs"].copy(src, dest_path)
        else:
            Path(dest_path).parent.mkdir(parents=True, exist_ok=True)
            s3_client = boto3.client("s3")
            s3_client.download_file(TRUTH_DATA_BUCKET, s3_key, str(dest_path))
    except Exception as err:
        raise RuntimeError(
            f"Could not copy {file_desc} from {src}. "
            f"If this machine has no AWS credentials or no internet access, pre-stage "
            f"the file at {dest_path} and rerun; files already present in the output "
            f"directory are not re-downloaded."
        ) from err
    logger.info(f"Copied {file_desc} to {dest_path}")


def coerce_vacant_join_keys(catalogue_df: pl.DataFrame) -> pl.DataFrame:
    """Fill null tenure and federal poverty level on vacant catalogue rows with "Not Available".

    Args:
        catalogue_df: Catalogue data

    Returns:
        Catalogue data with vacant row join keys aligned to the buildstock sample's labels
    """

    is_vacant = pl.col("in.vacancy_status").eq_missing("Vacant")
    for column in ["in.tenure", "in.federal_poverty_level"]:
        coerced = catalogue_df.filter(is_vacant & pl.col(column).is_null()).height
        if coerced:
            logger.info(f"Coercing {column} to 'Not Available' on {coerced} vacant catalogue rows")
            catalogue_df = catalogue_df.with_columns(
                pl.when(is_vacant & pl.col(column).is_null())
                .then(pl.lit("Not Available"))
                .otherwise(pl.col(column))
                .alias(column)
            )

    return catalogue_df


def _ensure_truth_file(output_dir: FsspecOutputDir, file_name: str, s3_key: str, file_desc: str) -> str:
    """Return the path to a truth-data file below the output directory, downloading it if absent.

    Args:
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem
        file_name: Name of the file within the output directory
        s3_key: Key of the file within TRUTH_DATA_BUCKET
        file_desc: Human readable description used in log and error messages

    Returns:
        The path to the file on the output filesystem
    """

    local_path = f"{output_dir['fs_path']}/{file_name}"
    if not output_dir["fs"].exists(local_path):
        _download_truth_file(output_dir, local_path, s3_key, file_desc)

    return local_path


def scan_catalogue(output_dir: FsspecOutputDir, catalogue_file_version: str) -> pl.LazyFrame:
    """Scan the catalogue file, downloading it if necessary, and derive its geography columns.

    Returned lazily: the catalogue is one row per US housing unit, so reading it whole costs
    more memory than the rest of the pipeline put together. Callers that only need part of it,
    or that stream it out again, should never materialise it.

    Vacant row join keys are NOT coerced here, because doing so needs a row count to log and so
    would force the frame. coerce_vacant_join_keys is applied per partition instead, once the
    catalogue has been split into pieces small enough to hold.

    Args:
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem
        catalogue_file_version: Version string for catalogue file (e.g., 'v4')

    Returns:
        Polars LazyFrame over the catalogue, with the gisjoin and state columns derived
    """

    # Construct file path for catalogue file, downloading it if it isn't staged already
    catalogue_file = f"pums_2019_5yrs_acs_catalogue_{catalogue_file_version}.parquet"
    catalogue_path = _ensure_truth_file(
        output_dir, catalogue_file, f"truth_data/v01/StockE/{catalogue_file}", "Catalogue file"
    )

    # Scan the catalogue and add county_gisjoin and state_gisjoin, the leading 8 and 3
    # characters of the tract gisjoin respectively
    logger.info(f"Scanning catalogue file from {catalogue_path}")
    catalogue_lf = pl.scan_parquet(
        _polars_path(output_dir, catalogue_file), storage_options=output_dir["storage_options"]
    ).with_columns(
        pl.col("tract_gisjoin").str.slice(0, 8).alias("county_gisjoin"),
        pl.col("tract_gisjoin").str.slice(0, 3).alias("state_gisjoin"),
    )

    # Rename columns to match expected format
    catalogue_lf = catalogue_lf.rename(
        {
            "tract_gisjoin": "in.nhgis_tract_gisjoin",
            "puma_gisjoin": "in.nhgis_puma_gisjoin",
            "county_gisjoin": "in.nhgis_county_gisjoin",
            "state_gisjoin": "in.nhgis_state_gisjoin",
            "Tenure": "in.tenure",
            "Vacancy Status": "in.vacancy_status",
            "Geometry Building Type RECS": "in.geometry_building_type_recs",
            "Vintage": "in.vintage",
            "Heating Fuel": "in.heating_fuel",
            "Federal Poverty Level": "in.federal_poverty_level",
        }
    )

    # Load state-census region map
    state_table_path = _ensure_truth_file(
        output_dir,
        "state_region_division_table.csv",
        "truth_data/v01/EIA/CBECS/state_region_division_table.csv",
        "State table file",
    )

    # Read state table
    logger.info(f"Reading state table file from {state_table_path}")
    with output_dir["fs"].open(state_table_path, "rb") as f:
        state_table_df = pl.read_csv(f)

    # Make the FIPS code a string with a "G" and leading zeros, and map it to state abbreviations
    state_table_df = state_table_df.with_columns(
        (pl.lit("G") + pl.col("FIPS Code").cast(pl.Utf8).str.zfill(2)).alias("in.nhgis_state_gisjoin"),
        pl.col("State Code").alias("in.state"),
    )

    # Join the state abbreviations onto the catalogue
    catalogue_lf = catalogue_lf.join(
        state_table_df.select(["in.nhgis_state_gisjoin", "in.state"]).lazy(),
        on="in.nhgis_state_gisjoin",
        how="left",
    )

    return catalogue_lf


def load_catalogue_file(output_dir: FsspecOutputDir, catalogue_file_version: str) -> pl.DataFrame:
    """Load and preprocess catalogue file, downloading from S3 if necessary.

    Vacant rows are given the literal "Not Available" for tenure and federal poverty level so
    they match the buildstock sample, which labels vacant buildings that way. Heating fuel
    needs no such coercion: the catalogue carries a real fuel on a vacant row, and a null
    left in one is handled by allocate_buildings_to_geography's released join.

    This reads the whole catalogue into memory, which for the national catalogue is around
    15 GB. create_allocated_weights does not use it; it streams through scan_catalogue
    instead. It remains for callers working with a catalogue small enough to hold.

    Args:
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem
        catalogue_file_version: Version string for catalogue file (e.g., 'v4')

    Returns:
        Polars DataFrame with catalogue data including county_gisjoin column
    """

    catalogue_df = scan_catalogue(output_dir, catalogue_file_version).collect()

    # Align vacant row join keys with how the buildstock sample labels vacant buildings
    return coerce_vacant_join_keys(catalogue_df)

# Separates the county and PUMA gisjoins in the keys of a cell-keyed sampling regions file (v5, v6)
CELL_KEY_SEPARATOR = "|"


def load_sampling_regions(output_dir: FsspecOutputDir, sampling_region_version: str) -> pl.DataFrame:
    """Load sampling regions mapping, downloading from S3 if necessary.

    v1 and v3 map counties to regions ({"G0100010": 7}); v5 and v6 map County x PUMA cells
    ({"G0100010|G01002100": 10602}), and covers California itself.

    Args:
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem
        sampling_region_version: Version string for sampling regions file (e.g., 'v1')

    Returns:
        Polars DataFrame of in.sampling_region_id keyed by in.nhgis_county_gisjoin, plus
        in.nhgis_puma_gisjoin for a cell-keyed version (see sampling_region_key_columns)
    """

    # Construct file path for sampling regions JSON file, downloading it if it isn't staged already
    sampling_regions_file = f"sampling_regions_{sampling_region_version}.json"
    sample_regions_local_path = _ensure_truth_file(
        output_dir,
        sampling_regions_file,
        f"truth_data/v01/StockE/{sampling_regions_file}",
        "Sampling regions file",
    )

    # Load JSON file containing county to sampling region mappings
    logger.info(f"Reading sample file from {sample_regions_local_path}")
    with output_dir["fs"].open(sample_regions_local_path, "r") as f:
        sampling_regions_dict = json.load(f)

    if any(CELL_KEY_SEPARATOR in key for key in sampling_regions_dict):
        counties, pumas = zip(*(key.split(CELL_KEY_SEPARATOR) for key in sampling_regions_dict))
        return pl.DataFrame(
            {
                "in.nhgis_county_gisjoin": list(counties),
                "in.nhgis_puma_gisjoin": list(pumas),
                "in.sampling_region_id": list(sampling_regions_dict.values()),
            }
        )

    # Manually add in Oglala Lakota County, SD which used to be Shannon county (G4601130).
    # v1 predates the rename and carries only the retired code, so the county has to be added.
    # Later versions carry it themselves under ids of their own, and region 34 is not valid in
    # them, so only fill the gap rather than overwriting what the file says.
    sampling_regions_dict.setdefault("G4601020", 34)

    # Convert dictionary to DataFrame
    sampling_regions_df = pl.DataFrame(
        {
            "in.nhgis_county_gisjoin": list(sampling_regions_dict.keys()),
            "in.sampling_region_id": list(sampling_regions_dict.values()),
        }
    )
    return sampling_regions_df


def sampling_region_key_columns(sampling_regions_df: pl.DataFrame) -> list[str]:
    """The catalogue columns a sampling regions mapping is keyed by: county, or county and PUMA."""

    return [col for col in ("in.nhgis_county_gisjoin", "in.nhgis_puma_gisjoin") if col in sampling_regions_df.columns]


def no_cec_climate_zones() -> pl.DataFrame:
    """An empty CEC lookup, for versions whose regions cover California themselves (v5, v6)."""

    return pl.DataFrame(schema={"in.nhgis_tract_gisjoin": pl.Utf8, "in.sampling_region_id": pl.Int64})


def load_cec_climate_zones(output_dir: FsspecOutputDir) -> pl.DataFrame:
    """Load CEC climate zone to sampling region mapping.

    Args:
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem

    Returns:
        Polars DataFrame with tract_gisjoin to sampling_region mapping for California
    """

    # Define which CEC climate zones map to which sampling regions
    # California uses climate zone-based sampling instead of county-based
    ca_regions_lkup = {
        "CEC1": 100,
        "CEC2": 100,
        "CEC3": 101,
        "CEC4": 102,
        "CEC5": 102,
        "CEC6": 103,
        "CEC7": 103,
        "CEC8": 104,
        "CEC9": 105,
        "CEC10": 106,
        "CEC11": 107,
        "CEC12": 107,
        "CEC13": 108,
        "CEC14": 109,
        "CEC15": 109,
        "CEC16": 110,
    }

    # Construct file path for CEC climate zone lookup file, downloading it if it isn't staged already
    cec_2010_cz_lkup_file = "cec_cz_by_tract_2010_lkup.json"
    cec_2010_cz_lkup_local_path = _ensure_truth_file(
        output_dir,
        cec_2010_cz_lkup_file,
        f"truth_data/v01/StockE/{cec_2010_cz_lkup_file}",
        "CEC 2010 CZ lookup file",
    )

    # Load JSON file containing tract to CEC climate zone mappings
    logger.info(f"Reading CEC 2010 CZ lookup file from {cec_2010_cz_lkup_local_path}")
    with output_dir["fs"].open(cec_2010_cz_lkup_local_path, "r") as f:
        cec_2010_cz_lkup_dict = json.load(f)

    # Convert to DataFrame and map CEC zones to sampling region numbers
    cec_2010_cz_lkup_df = pl.DataFrame(
        {
            "in.nhgis_tract_gisjoin": list(cec_2010_cz_lkup_dict.keys()),
            "in.sampling_region_id": list(cec_2010_cz_lkup_dict.values()),
        }
    )
    cec_2010_cz_lkup_df = cec_2010_cz_lkup_df.with_columns(
        pl.col("in.sampling_region_id").replace(ca_regions_lkup)
    )

    # This is future proofing code for the world where we upgrade to the 2020 census geographies
    # # Read cec_cz_by_tract_2020_lkup.json from local path or download from S3 if not found
    # cec_2020_cz_lkup_file = "cec_cz_by_tract_2020_lkup.json"
    # cec_2020_cz_lkup_local_path = f"{output_dir['fs_path']}/{cec_2020_cz_lkup_file}"
    # if not output_dir["fs"].exists(cec_2020_cz_lkup_local_path):
    #     logger.info(f"CEC 2020 CZ lookup file not found locally, downloading from S3")
    #     s3_client = boto3.client('s3')
    #     s3_client.download_file(
    #         'resstock-core', f'truth_data/v01/StockE/{cec_2020_cz_lkup_file}', str(cec_2020_cz_lkup_local_path)
    #     )
    #     logger.info(f"Downloaded CEC 2020 CZ lookup file to {cec_2020_cz_lkup_local_path}")
    # logger.info(f"Reading CEC 2020 CZ lookup file from {cec_2020_cz_lkup_local_path}")
    # with open(cec_2020_cz_lkup_local_path, 'r') as f:
    #     cec_2020_cz_lkup_dict = json.load(f)
    # cec_2020_cz_lkup_df = pl.DataFrame({
    #     "in.nhgis_tract_gisjoin": list(cec_2020_cz_lkup_dict.keys()),
    #     "in.sampling_region_id": list(cec_2020_cz_lkup_dict.values())
    # })
    # cec_2020_cz_lkup_df = cec_2020_cz_lkup_df.with_columns(pl.col('in.sampling_region_id').replace(ca_regions_lkup))

    return cec_2010_cz_lkup_df

def assign_sampling_regions(
    catalogue: pl.LazyFrame, sampling_regions_df: pl.DataFrame, cec_2010_cz_lkup_df: pl.DataFrame,
) -> pl.LazyFrame:
    """Attach the sampling region each catalogue row falls in.

    Uses county-based (v1, v3) or County x PUMA-based (v5, v6) sampling regions, and for the
    county-based versions CEC climate zone-based sampling regions for California tracts.

    The assignment depends only on the tract, county and PUMA gisjoins, so it can be applied
    to the catalogue itself or to just its distinct geographies. Rows in neither lookup
    keep a null region; validate_sampling_region_coverage is what rejects those.

    Args:
        catalogue: Catalogue data with tract, county and PUMA information
        sampling_regions_df: County (or County x PUMA) to sampling region mapping
        cec_2010_cz_lkup_df: California tract to sampling region mapping via CEC climate zones
            (empty for v5 and v6)

    Returns:
        LazyFrame with an in.sampling_region_id column, as a string to match the type in bs_df
    """

    # Join catalogue with county or cell-based sampling regions (covers most of US, or all of it for v5 and v6)
    lf = catalogue.join(sampling_regions_df.lazy(), on=sampling_region_key_columns(sampling_regions_df), how="left")

    # Join with CEC climate zone-based sampling regions (covers California)
    lf = lf.join(cec_2010_cz_lkup_df.lazy(), on="in.nhgis_tract_gisjoin", how="left", suffix="_cec2010")
    # lf = lf.join(cec_2020_cz_lkup_df.lazy(), on="in.nhgis_tract_gisjoin", how="left", suffix="_cec2020")

    # Use county-based region, falling back to CEC climate zone region for CA tracts.
    # Cast to string to match the type in bs_df, via Int64 so the label is "34" not "34.0".
    lf = lf.with_columns(
        pl.coalesce(
            [
                pl.col("in.sampling_region_id"),
                pl.col(
                    "in.sampling_region_id_cec2010"
                ),  # , pl.col("sampling_region_cec2020")
            ]
        )
        .cast(pl.Int64)
        .cast(pl.Utf8)
        .alias("in.sampling_region_id")
    )

    # Clean up temporary columns
    return lf.drop(["in.sampling_region_id_cec2010"])  # , "in.sampling_region_id_cec2020"])


def validate_sampling_region_coverage(
    catalogue: pl.LazyFrame, sampling_regions_df: pl.DataFrame, cec_2010_cz_lkup_df: pl.DataFrame,
) -> None:
    """Check that every geography in the catalogue maps to a sampling region.

    The check runs over the catalogue's distinct tract/county pairs rather than its rows.
    A region is a function of those two columns alone, so this reaches the same verdict as
    checking every row while reading two columns of the catalogue instead of all of them.

    Args:
        catalogue: Catalogue data with tract and county information
        sampling_regions_df: County to sampling region mapping
        cec_2010_cz_lkup_df: California tract to sampling region mapping via CEC climate zones

    Raises:
        ValueError: If any geography is missing a sampling region assignment
    """

    logger.info("Checking that every catalogue geography maps to a sampling region")
    geographies = catalogue.select(
        pl.col("in.nhgis_tract_gisjoin"), *[pl.col(col) for col in sampling_region_key_columns(sampling_regions_df)]
    ).unique()
    assigned = assign_sampling_regions(geographies, sampling_regions_df, cec_2010_cz_lkup_df)

    # Only the region column is checked; this frame carries the two geography columns alone
    missing_region = assigned.filter(pl.col("in.sampling_region_id").is_null()).collect(engine="streaming")
    if missing_region.height > 0:
        missing_counties = missing_region["in.nhgis_county_gisjoin"].unique().to_list()
        missing_tracts = missing_region["in.nhgis_tract_gisjoin"].unique().to_list()
        raise ValueError(
            f"\n{missing_region.height} census tracts are missing sampling regions.\n"
            f"Missing counties: {missing_counties}.\n"
            f"Missing tracts: {missing_tracts}"
        )
    logger.info("Successfully assigned sampling regions")


def merge_geographical_data(
    catalogue_df: pl.DataFrame, sampling_regions_df: pl.DataFrame, cec_2010_cz_lkup_df: pl.DataFrame,
) -> pl.DataFrame:
    """Merge catalogue with sampling region assignments, in memory.

    create_allocated_weights does not use this; it streams the same assignment through
    partition_catalogue_by_sampling_region instead. It remains for callers working with a
    catalogue small enough to hold.

    Args:
        catalogue_df: Catalogue data with tract and county information
        sampling_regions_df: County to sampling region mapping
        cec_2010_cz_lkup_df: California tract to sampling region mapping via CEC climate zones

    Returns:
        Merged DataFrame with an in.sampling_region_id column assigned for all rows

    Raises:
        ValueError: If any rows are missing sampling region assignments
    """

    logger.info("Merging catalogue and sample regions data")
    validate_sampling_region_coverage(catalogue_df.lazy(), sampling_regions_df, cec_2010_cz_lkup_df)

    return assign_sampling_regions(catalogue_df.lazy(), sampling_regions_df, cec_2010_cz_lkup_df).collect()


def _file_index_suffix(index_in_partition: int) -> str:
    """The file name suffix for the index_in_partition'th file of one partition.

    pl.PartitionBy starts a new file whenever a partition passes approximate_bytes_per_file
    (4 GiB in memory by default) and asks the file_path_provider for each one. A provider that
    ignores the index returns the same path every time, and each file then overwrites the one
    before it, keeping only a partition's last 4 GiB. The first file keeps the unsuffixed name.
    """

    return "" if index_in_partition == 0 else f"_{index_in_partition}"


def _region_partition_path(region_id: str, index_in_partition: int = 0) -> str:
    """Return the path of one file of a region's partition, relative to the partition directory."""

    return (
        f"{SAMPLING_REGION_PARTITION}={region_id}/"
        f"{SAMPLING_REGION_PARTITION}_{region_id}{_file_index_suffix(index_in_partition)}.parquet"
    )


def check_partitioned_row_count(output_dir: FsspecOutputDir, file_glob: str, expected: int, desc: str) -> None:
    """Raise if the files a partitioned sink wrote do not hold exactly the rows it was given.

    Counts from the parquet footers, so no data is read. Catches files that overwrote each
    other and files left over from an earlier write.

    Args:
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem
        file_glob: Glob matching every file the sink wrote, as polars reads it
        expected: Rows passed to the sink
        desc: What the files hold, for the error message

    Raises:
        ValueError: If the row counts differ
    """

    output_dir["fs"].invalidate_cache()
    written = (
        pl.scan_parquet(file_glob, storage_options=output_dir["storage_options"]).select(pl.len()).collect().item()
    )
    if written != expected:
        raise ValueError(f"The {desc} files hold {written:,} rows, but {expected:,} were written to them: {file_glob}")


def _read_staging_record(output_dir: FsspecOutputDir, partition_dir: str) -> dict | None:
    """Return the versions recorded for the staged partitions, or None if there is no record."""

    path = f"{partition_dir}/{STAGING_RECORD}"
    if not output_dir["fs"].exists(path):
        return None
    with output_dir["fs"].open(path, "r") as f:
        return json.load(f)


def _write_staging_record(output_dir: FsspecOutputDir, partition_dir: str, record: dict) -> None:
    """Record which versions built the staged partitions."""

    with output_dir["fs"].open(f"{partition_dir}/{STAGING_RECORD}", "w") as f:
        json.dump(record, f)


def staged_region_ids(output_dir: FsspecOutputDir, partition_dir: str) -> set[str]:
    """The sampling region ids that have a staged catalogue partition."""

    output_dir["fs"].invalidate_cache()
    return {
        Path(p).parent.name.split("=", 1)[1]
        for p in output_dir["fs"].glob(f"{partition_dir}/*/*.parquet")
    }


def batch_regions_by_rows(region_rows: dict[str, int], max_rows: int) -> list[list[str]]:
    """Group sampling regions into passes holding at most max_rows catalogue rows each.

    Regions are taken in id order and added to the current pass until the next one would take
    it over max_rows. A region larger than max_rows on its own gets a pass to itself, since a
    region cannot be split across passes.

    Args:
        region_rows: Catalogue rows in each sampling region
        max_rows: Most rows a pass should hold

    Returns:
        The region ids of each pass, every region in exactly one pass
    """

    passes: list[list[str]] = []
    current: list[str] = []
    current_rows = 0
    for region_id in sorted(region_rows):
        rows = region_rows[region_id]
        if current and current_rows + rows > max_rows:
            passes.append(current)
            current, current_rows = [], 0
        current.append(region_id)
        current_rows += rows
    if current:
        passes.append(current)

    return passes


def partition_catalogue_by_sampling_region(
    output_dir: FsspecOutputDir,
    catalogue_file_version: str = "v4",
    sampling_region_version: str = "v1",
    rewrite: bool = False,
    rows_per_pass: int = STAGING_ROWS_PER_PASS,
) -> str:
    """Stage the catalogue as one parquet file per sampling region.

    The catalogue is never resident whole. It is first streamed once, with its sampling
    regions assigned, to a single file; that file is then split by region in passes of at
    most rows_per_pass rows, since a partitioned write holds every open region's rows until
    they fill a row group (see STAGING_ROWS_PER_PASS). The result is the working set for the
    allocation, which then reads a region at a time.

    The pass is skipped when the partitions are already staged with the same catalogue and
    sampling region versions, so a rerun after a failure later in the pipeline does not repeat
    it. The versions that built them are kept in STAGING_RECORD; partitions staged with other
    versions, or with no record of their versions, are deleted and rebuilt. Pass rewrite=True
    to rebuild regardless.

    Args:
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem
        catalogue_file_version: Version of catalogue file to use
        sampling_region_version: Version of sampling regions file to use
        rewrite: Rebuild the partitions even when they are already present
        rows_per_pass: Most catalogue rows staged in one partitioning pass

    Returns:
        The path of the partition directory
    """

    partition_dir = _polars_path(output_dir, CATALOGUE_PARTITION_DIR)
    # s3fs caches directory listings, and the partitions are written by polars' own object
    # store rather than through this handle, so every glob here reads a fresh listing
    output_dir["fs"].invalidate_cache()
    existing = output_dir["fs"].glob(f"{partition_dir}/*/*.parquet")
    wanted = {
        "catalogue_file_version": catalogue_file_version,
        "sampling_region_version": sampling_region_version,
    }
    if existing and not rewrite:
        staged_with = _read_staging_record(output_dir, partition_dir)
        if staged_with == wanted:
            logger.info(f"Reusing {len(existing)} staged catalogue partitions in {partition_dir}")
            return partition_dir
        logger.warning(
            f"The {len(existing)} catalogue partitions in {partition_dir} were staged with "
            f"{staged_with or 'no record of their versions'}, not {wanted}; rebuilding them"
        )
        rewrite = True
    if existing and rewrite:
        # Region ids differ between versions, so a partition left over from another version
        # would otherwise survive the rebuild alongside the new ones
        output_dir["fs"].rm(partition_dir, recursive=True)
        output_dir["fs"].invalidate_cache()

    catalogue_lf = scan_catalogue(output_dir, catalogue_file_version)
    sampling_regions_df = load_sampling_regions(output_dir, sampling_region_version)
    # Cell-keyed versions (v5, v6) cluster California like every other state, so the CEC zones do not apply
    if "in.nhgis_puma_gisjoin" in sampling_regions_df.columns:
        cec_2010_cz_lkup_df = no_cec_climate_zones()
    else:
        cec_2010_cz_lkup_df = load_cec_climate_zones(output_dir)

    # Reject a catalogue with geographies outside the lookups before spending a pass on it
    validate_sampling_region_coverage(catalogue_lf, sampling_regions_df, cec_2010_cz_lkup_df)

    logger.info(f"Staging the catalogue by sampling region to {partition_dir}")
    tstart = datetime.datetime.now()

    # Assign the regions once, in a plain streaming write whose memory does not grow with the
    # catalogue, so the partitioning passes below each read this file rather than redoing the joins
    assigned_path = f"{partition_dir}/{STAGING_ASSIGNED_FILE}"
    assign_sampling_regions(catalogue_lf, sampling_regions_df, cec_2010_cz_lkup_df).sink_parquet(
        assigned_path,
        compression="zstd",
        storage_options=output_dir["storage_options"],
        mkdir=True,
    )
    assigned_lf = pl.scan_parquet(assigned_path, storage_options=output_dir["storage_options"])

    # Split by region a few passes at a time, each pass's regions holding at most rows_per_pass rows
    region_rows = dict(
        assigned_lf.group_by("in.sampling_region_id").len().collect(engine="streaming").iter_rows()
    )
    passes = batch_regions_by_rows(region_rows, rows_per_pass)
    for pass_num, pass_regions in enumerate(passes, start=1):
        logger.info(
            f"Staging pass {pass_num} of {len(passes)}: {len(pass_regions)} sampling regions, "
            f"{sum(region_rows[r] for r in pass_regions):,} rows"
        )
        assigned_lf.filter(pl.col("in.sampling_region_id").is_in(pass_regions)).sink_parquet(
            pl.PartitionBy(
                f"{partition_dir}/",
                key="in.sampling_region_id",
                include_key=True,
                file_path_provider=lambda args: _region_partition_path(
                    args.partition_keys.row(0)[0], args.index_in_partition
                ),
            ),
            compression="zstd",
            storage_options=output_dir["storage_options"],
            mkdir=True,
        )
    output_dir["fs"].rm(assigned_path)

    check_partitioned_row_count(
        output_dir,
        f"{partition_dir}/*/*.parquet",
        catalogue_lf.select(pl.len()).collect().item(),
        "staged catalogue",
    )
    n_partitions = len({Path(p).parent.name for p in output_dir["fs"].glob(f"{partition_dir}/*/*.parquet")})
    _write_staging_record(output_dir, partition_dir, wanted)
    logger.info(
        f"Staged the catalogue as {n_partitions} sampling region partitions in "
        f"{(datetime.datetime.now() - tstart).total_seconds():.0f} seconds"
    )

    return partition_dir


def iter_sampling_region_partitions(
    output_dir: FsspecOutputDir, partition_dir: str
) -> Iterator[tuple[str, pl.DataFrame]]:
    """Yield each sampling region's catalogue rows in turn.

    Only one region is held at a time, and the caller is expected to drop it before the next
    is read. Regions are yielded in a stable order so a run's logs line up between reruns; the
    allocation itself does not depend on the order, because each region draws off its own seed.

    Args:
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem
        partition_dir: Partition directory from partition_catalogue_by_sampling_region

    Yields:
        Tuples of (sampling region id, that region's catalogue rows)
    """

    # One directory per region, holding one or more parquet files. The listing cache is
    # dropped first: the partitions may have been written moments ago by a different client
    output_dir["fs"].invalidate_cache()
    region_dirs = sorted({Path(p).parent.name for p in output_dir["fs"].glob(f"{partition_dir}/*/*.parquet")})
    if not region_dirs:
        raise FileNotFoundError(
            f"No catalogue partitions found in {partition_dir}, "
            f"call partition_catalogue_by_sampling_region() first."
        )

    for region_dir in region_dirs:
        region_id = region_dir.split("=", 1)[1]
        region_glob = f"{partition_dir}/{region_dir}/*.parquet"
        # hive_partitioning is off so the region only ever arrives as the column inside the
        # files, rather than also being parsed a second time out of the directory name
        geo_df = pl.read_parquet(
            region_glob, hive_partitioning=False, storage_options=output_dir["storage_options"]
        )
        yield region_id, geo_df


def draw_from_pools(df: pl.DataFrame, rng: np.random.Generator) -> pl.DataFrame:
    """Replace each row's list of candidate buildings with one building drawn from it.

    Every row gets its own uniform variate, so the draw is independent row to row and uniform
    over that row's pool. Rows whose pool is null, because the join found no matching buildings,
    keep a null bldg_id.

    Args:
        df: Frame whose bldg_id column holds a list of candidate buildings per row
        rng: Seeded generator supplying one uniform variate per row

    Returns:
        Frame with bldg_id reduced to a single drawn building per row
    """

    return (
        df.with_columns(pl.Series("draw", rng.random(df.height), dtype=pl.Float64))
        .with_columns(
            pl.col("bldg_id").list.get(
                (pl.col("draw") * pl.col("bldg_id").list.len()).floor().cast(pl.Int64),
                null_on_oob=True,
            )
        )
        .drop("draw")
    )


def draw_on_keys(
    geo_subset: pl.DataFrame, bs_df: pl.DataFrame, keys: list[str], rng: np.random.Generator
) -> pl.DataFrame:
    """Draw one building per catalogue row out of the pool sharing its values of `keys`.

    Args:
        geo_subset: Catalogue rows still needing a building
        bs_df: Buildstock sample data with building characteristics
        keys: Characteristics that must agree between a catalogue row and its building
        rng: Seeded generator supplying one uniform variate per row

    Returns:
        The catalogue rows with a bldg_id column, null where the pool was empty
    """

    # Group buildstock buildings by the key characteristics to create pools of similar
    # buildings, then join those pools onto the catalogue rows that share them. Pool order
    # is held stable so that a given seed reproduces a given allocation.
    grouped_df = bs_df.group_by(keys).agg(pl.col("bldg_id").unique(maintain_order=True))
    joined_df = geo_subset.lazy().join(grouped_df.lazy(), on=keys, how="left").collect()

    return draw_from_pools(joined_df, rng)


def allocate_down_the_ladder(
    geo_subset: pl.DataFrame, bs_df: pl.DataFrame, keys: list[str], rng: np.random.Generator
) -> pl.DataFrame:
    """Draw a building for every catalogue row, widening the pool for rows that find none.

    Rows are first matched on the full `keys`. Whatever finds an empty shelf is retried on each
    remaining rung of FALLBACK_LADDER, drawing from a pool widened over the keys that rung
    releases. Rows the last rung still cannot fill keep a null bldg_id. The rung that filled a
    row, or UNMATCHED_STAGE, is recorded in fallback_stage.

    Args:
        geo_subset: Catalogue rows sharing a matching regime, occupied or vacant
        bs_df: Buildstock sample data with building characteristics
        keys: Characteristics matched on the first rung
        rng: Seeded generator supplying one uniform variate per row per rung

    Returns:
        The catalogue rows with bldg_id and fallback_stage columns
    """

    filled_frames = []
    remaining = geo_subset
    # The first rung always runs, so an empty subset still yields a frame carrying the columns
    for stage, released_keys in FALLBACK_LADDER:
        stage_keys = [key for key in keys if key not in released_keys]
        drawn = draw_on_keys(remaining, bs_df, stage_keys, rng).with_columns(
            pl.lit(stage).alias("fallback_stage")
        )
        filled_frames.append(drawn.filter(pl.col("bldg_id").is_not_null()))
        remaining = drawn.filter(pl.col("bldg_id").is_null()).drop(["bldg_id", "fallback_stage"])
        if remaining.height == 0:
            break

    if remaining.height:
        filled_frames.append(
            remaining.with_columns(
                pl.lit(None, dtype=bs_df.schema["bldg_id"]).alias("bldg_id"),
                pl.lit(UNMATCHED_STAGE).alias("fallback_stage"),
            )
        )

    return pl.concat(filled_frames, how="vertical")


def allocate_buildings_to_geography(
    geo_df: pl.DataFrame,
    bs_df: pl.DataFrame,
    seed: int | Sequence[int] | None = DEFAULT_ALLOCATION_SEED,
    log_stages: bool = True,
) -> tuple[pl.DataFrame, pl.DataFrame]:
    """Allocate buildings from sample to geographical units.

    Groups buildings by key characteristics, then draws one building uniformly at random for
    each row in the geographical catalogue. Every row carrying a heating fuel matches on all
    of ALLOCATION_KEYS, vacant and occupied alike: heating fuel is a property of the dwelling,
    so a vacant unit has one and the catalogue supplies it. Only a vacant row whose fuel is
    null matches on VACANT_ALLOCATION_KEYS instead, drawing across the fuels the sample's
    vacant buildings happen to carry. Rows that match no building on those keys walk the
    FALLBACK_LADDER, which releases vintage and then federal poverty level as well.

    The occupied subset is allocated first and off the same generator, so a catalogue whose
    vacant rows have changed reproduces its occupied allocation building for building.

    The frame passed in is held for the duration, and the join against the candidate pools
    needs several times its size again while it runs, so callers with a national catalogue
    should pass one sampling region at a time rather than the whole thing. See
    CATALOGUE_PARTITION_DIR.

    Args:
        geo_df: Geographical data with sampling regions assigned
        bs_df: Buildstock sample data with building characteristics
        seed: Seed for the random draws so identical inputs produce identical
            allocations. Pass None for unseeded (non-reproducible) allocation, or the
            output of region_seed() when allocating a single sampling region.
        log_stages: Log the fallback stage breakdown for this allocation. Callers running
            a region at a time set this False and report the totals across regions instead.

    Returns:
        Tuple of (allocated_df, fkt) where:
            - allocated_df: Full allocation with all columns, including fallback_stage
            - fkt: Foreign key table with bldg_id, tract_gisjoin, and puma_gisjoin
    """

    logger.info(f"Allocating simulated buildings to geographical units (seed={seed})")
    rng = np.random.default_rng(seed)
    is_vacant = pl.col("in.vacancy_status").eq_missing("Vacant")
    has_fuel = pl.col("in.heating_fuel").is_not_null()

    # A catalogue that supplies every vacant fuel leaves the third subset empty and never
    # exercises the released join. It is kept for one that does not, so a null reaching here
    # still places its row instead of dropping it — the same belt-and-braces
    # coerce_vacant_join_keys applies to tenure and federal poverty level. Only vacant rows
    # are eligible for it: an occupied row is expected to carry a fuel, and one that does not
    # should surface as a miss rather than quietly draw from a wider pool.
    fuelless_rows = geo_df.filter(is_vacant & ~has_fuel).height
    if fuelless_rows:
        logger.info(
            f"Releasing in.heating_fuel from the join on {fuelless_rows} vacant catalogue "
            f"rows that carry none"
        )

    # Built one at a time, and the subset dropped as soon as it has been allocated, so that
    # only one subset of the catalogue is ever resident alongside geo_df itself
    allocated_frames = []
    subsets = [
        (ALLOCATION_KEYS, ~is_vacant),
        (ALLOCATION_KEYS, is_vacant & has_fuel),
        (VACANT_ALLOCATION_KEYS, is_vacant & ~has_fuel),
    ]
    for keys, row_filter in subsets:
        geo_subset = geo_df.filter(row_filter)
        allocated_frames.append(allocate_down_the_ladder(geo_subset, bs_df, keys, rng))
        del geo_subset

    allocated_df = pl.concat(allocated_frames, how="vertical")
    del allocated_frames
    if log_stages:
        log_fallback_stages(allocated_df)

    # Extract foreign key table with building-to-geography mappings
    fkt = allocated_df.select(
        [pl.col("bldg_id"), pl.col("in.nhgis_tract_gisjoin"), pl.col("in.nhgis_puma_gisjoin")]
    )

    return allocated_df, fkt


def stage_counts(allocated_df: pl.DataFrame) -> dict[str, int]:
    """Count allocated rows by the ladder rung that filled them.

    Args:
        allocated_df: Allocation carrying a fallback_stage column

    Returns:
        Row count per stage, in ladder order and omitting stages no row reached
    """

    counts = dict(allocated_df.group_by("fallback_stage").len().iter_rows())

    return {stage: counts[stage] for stage in FALLBACK_STAGES if stage in counts}


def log_fallback_stages(allocated_df: pl.DataFrame) -> None:
    """Log how many rows each rung of the fallback ladder filled.

    Args:
        allocated_df: Allocation carrying a fallback_stage column
    """

    total = allocated_df.height
    for stage, count in stage_counts(allocated_df).items():
        share = count / total if total else 0.0
        logger.info(f"Fallback stage {stage}: {count} rows ({share:.4%})")


def report_allocation_misses(
    misses: pl.DataFrame | pl.LazyFrame,
    allocated_rows: int,
    by_stage: dict[str, int],
    output_dir: FsspecOutputDir | None = None,
    null_building_threshold: float = DEFAULT_NULL_BUILDING_THRESHOLD,
) -> pl.DataFrame | pl.LazyFrame:
    """Report the catalogue rows the fallback ladder left without a building.

    Takes the misses and the counts rather than the whole allocation, so that a run allocating
    one sampling region at a time never has to hold the full allocation.
    check_allocation_misses is the whole-frame form of this. The misses may be a LazyFrame, as
    create_allocated_weights passes them: a sample of few buildings leaves most of the
    catalogue unmatched, too many rows to hold, so they are counted and written in streaming
    passes instead.

    The threshold is applied to the residue left after the ladder, not to the rows that missed
    on the full keys, so it measures the stock that genuinely has nothing to stand in for it.
    The miss report is written before the threshold is applied so the rows are on disk to
    inspect even when the run is rejected, each carrying the fallback_stage it reached.

    Args:
        misses: The unallocated rows, carrying a fallback_stage column, in or out of memory
        allocated_rows: Total rows allocated, the denominator for the miss fraction
        by_stage: Row count per fallback stage across the whole allocation
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem, or
            None to skip writing the miss report
        null_building_threshold: Fraction of unallocated rows tolerated before raising

    Returns:
        The unallocated rows, as passed in

    Raises:
        ValueError: If the unallocated fraction exceeds null_building_threshold
    """

    by_status = dict(
        misses.lazy().group_by("in.vacancy_status").len().collect(engine="streaming").iter_rows()
    )
    miss_rows = sum(by_status.values())
    miss_fraction = miss_rows / allocated_rows if allocated_rows else 0.0
    logger.info(
        f"{miss_rows} of {allocated_rows} rows ({miss_fraction:.4%}) found no "
        f"matching building after the fallback ladder. By vacancy status: {by_status}. "
        f"Rows by stage: {by_stage}"
    )

    if output_dir is not None:
        write_parquet_file(output_dir, misses, "allocation_miss_report.parquet")

    if miss_fraction > null_building_threshold:
        missing_regions = (
            misses.lazy().select("in.sampling_region_id").unique().sort("in.sampling_region_id")
            .collect(engine="streaming")
        )
        raise ValueError(
            f"\n{miss_rows} rows ({miss_fraction:.4%}) found no matching building even "
            f"after releasing vintage and federal poverty level, above the "
            f"{null_building_threshold:.4%} threshold.\n"
            f"By vacancy status: {by_status}.\n"
            f"Rows by stage: {by_stage}.\n"
            f"Affected sampling regions: {missing_regions.to_series().to_list()}"
        )

    return misses


def check_allocation_misses(
    allocated_df: pl.DataFrame,
    output_dir: FsspecOutputDir | None = None,
    null_building_threshold: float = DEFAULT_NULL_BUILDING_THRESHOLD,
) -> pl.DataFrame:
    """Report catalogue rows the fallback ladder still left without a building.

    Args:
        allocated_df: Full allocation DataFrame carrying a fallback_stage column
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem, or
            None to skip writing the miss report
        null_building_threshold: Fraction of unallocated rows tolerated before raising

    Returns:
        The unallocated rows

    Raises:
        ValueError: If the unallocated fraction exceeds null_building_threshold
    """

    return report_allocation_misses(
        allocated_df.filter(pl.col("bldg_id").is_null()),
        allocated_df.height,
        stage_counts(allocated_df),
        output_dir,
        null_building_threshold,
    )


def write_parquet_file(output_dir: FsspecOutputDir, df: pl.DataFrame, file_name: str) -> None:
    """Write a DataFrame to parquet under the output directory, local or S3.

    Args:
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem
        df: DataFrame to write
        file_name: Name of the parquet file within the output directory
    """

    logger.info(f"Writing {file_name} to {output_dir['fs_path']}")
    file_path = Path(output_dir["fs_path"]) / file_name
    if isinstance(output_dir["fs"], s3fs.S3FileSystem):
        file_path = f"s3://{file_path.as_posix()}"

    with output_dir["fs"].open(str(file_path), "wb") as f:
        df.lazy().sink_parquet(f)


def write_allocated_weights_partition(
    output_dir: FsspecOutputDir, allocated_df: pl.DataFrame, region_id: str
) -> None:
    """Write one sampling region's allocation to the allocated weights cache.

    Args:
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem
        allocated_df: That region's allocation, including its fallback_stage and weight columns
        region_id: The sampling region the rows belong to
    """

    file_path = _polars_path(output_dir, ALLOCATED_WEIGHTS_DIR, _region_partition_path(region_id))
    if not isinstance(output_dir["fs"], s3fs.S3FileSystem):
        output_dir["fs"].mkdirs(str(Path(file_path).parent), exist_ok=True)

    with output_dir["fs"].open(file_path, "wb") as f:
        allocated_df.write_parquet(f, compression="zstd")


def write_allocated_weights(output_dir: FsspecOutputDir, allocated_df: pl.DataFrame) -> None:
    """Write a whole allocation to the allocated weights cache, split by sampling region.

    For allocations small enough to hold, such as the quota sampler's one row per simulated
    building. create_allocated_weights writes each region as it finishes it instead.

    Args:
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem
        allocated_df: Full allocation DataFrame
    """

    partitions = allocated_df.partition_by("in.sampling_region_id", as_dict=True)
    for (region_id,), region_df in partitions.items():
        write_allocated_weights_partition(output_dir, region_df, region_id)
    logger.info(f"Wrote allocated weights for {len(partitions)} sampling regions")


def write_foreign_key_table(output_dir: FsspecOutputDir) -> None:
    """Write the building-to-geography foreign key table from the cached allocated weights.

    Streamed straight from the partitioned cache rather than assembled in memory: at one row
    per US housing unit the table is far too long to hold, and nothing needs it in memory.

    Args:
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem
    """

    logger.info(f"Writing fkt.parquet to {output_dir['fs_path']}")
    fkt = get_cached_allocated_weights(output_dir).select(
        [pl.col("bldg_id"), pl.col("in.nhgis_tract_gisjoin"), pl.col("in.nhgis_puma_gisjoin")]
    )
    fkt.sink_parquet(
        _polars_path(output_dir, "fkt.parquet"),
        compression="zstd",
        storage_options=output_dir["storage_options"],
        mkdir=True,
    )


def check_building_sampling_regions(
    bs_df: pl.DataFrame, region_ids: set[str], sampling_region_version: str
) -> None:
    """Refuse to allocate buildings whose sampling region has no catalogue partition.

    The allocation draws each catalogue row's building from the row's own sampling region, so
    a building labelled with a region the catalogue does not have can never be drawn. That
    happens when the sample was drawn with one version of Sampling Region.tsv and the
    allocation is run with another: the region ids differ between versions, so most of the
    sample falls outside the catalogue and the run fails only at the miss-report threshold,
    after the whole allocation has been spent. Checking the labels up front catches it at once.

    Args:
        bs_df: The buildstock sample's allocation keys, with in.sampling_region_id
        region_ids: Sampling region ids that have a staged catalogue partition
        sampling_region_version: The version the partitions were staged with, for the message

    Raises:
        ValueError: If any building carries a sampling region the catalogue does not have
    """

    counts = bs_df.group_by("in.sampling_region_id").len()
    unknown = counts.filter(~pl.col("in.sampling_region_id").is_in(sorted(region_ids)))
    if unknown.height == 0:
        return
    n_unknown = int(unknown["len"].sum())
    examples = unknown.sort("len", descending=True)["in.sampling_region_id"].head(10).to_list()
    raise ValueError(
        f"\n{n_unknown:,} of {bs_df.height:,} buildings ({n_unknown / bs_df.height:.2%}) carry "
        f"{unknown.height} sampling region id(s) that the catalogue, staged with sampling region "
        f"version '{sampling_region_version}', does not have: {examples}.\n"
        f"The sample was most likely drawn with a different version of Sampling Region.tsv. "
        f"Run the allocation with the sampling_region_version the sample was drawn with."
    )


def create_allocated_weights_for_quota_sampler(
    simulation_outputs_file: str, output_dir: str, aws_profile_name=None
) -> None:
    """Create allocated weights specifically for the quota sampler.
    This version of the method simply uses the `weight` column already present
    in the simulation outputs from buildstockbatch.
    
    Args:
        simulation_outputs_file: Path to the simulation outputs Parquet file
        output_dir: Path to write output parquet files (local or S3)
        aws_profile_name: Optional AWS profile name for S3 access
    """

    # Set up filesystem for local or S3 for output file
    logger.debug(f"Setting up filesystem for output directory: {output_dir}")
    output_dir = setup_fsspec_filesystem(output_dir, aws_profile_name)

    # Load simulation outputs
    logger.info(f"Reading simulation outputs from {simulation_outputs_file}")
    sim_outs = pl.read_parquet(simulation_outputs_file)

    # Rename the "as-simulated" geography columns
    sim_outs = sim_outs.rename({"in.as_simulated_state": "in.state"})

    # Downselect to just the columns expected in allocated weights
    alloc_wts = sim_outs.select(
        [
            "bldg_id",
            "weight",
            "in.sampling_region_id",
            "in.tenure",
            "in.vacancy_status",
            "in.geometry_building_type_recs",
            "in.vintage",
            "in.heating_fuel",
            "in.federal_poverty_level",
            "in.state"
        ]
    )

    # Write output parquet files. The quota sampler's simulation outputs carry no tract or
    # puma gisjoin, so there is no building-to-geography mapping to write a real fkt from.
    write_allocated_weights(output_dir, alloc_wts)
    write_parquet_file(output_dir, alloc_wts, "fkt.parquet")
    logger.info("Completed creating allocated weights artifacts")


def create_allocated_weights(
    simulation_outputs_file: str,
    output_dir: str,
    aws_profile_name=None,
    catalogue_file_version="v4",
    sampling_region_version="v1",
    seed: int | None = DEFAULT_ALLOCATION_SEED,
    null_building_threshold: float = DEFAULT_NULL_BUILDING_THRESHOLD,
) -> None:
    """Create allocated weights table from raw sample file and write to output parquet.

    This is the top-level orchestration function that:
    1. Sets up the filesystem
    2. Stages the catalogue as one parquet partition per sampling region
    3. Loads the allocation keys of the buildstock sample
    4. For each sampling region, allocates its buildings to its geographical units, walking
       the fallback ladder for empty shelves, and writes that region's weights
    5. Writes the miss report and checks the fraction the ladder still left unallocated
    6. Writes the foreign key table

    The catalogue is never held whole. Peak memory is set by the largest single sampling
    region, so it does not grow with the size of the country covered; see
    CATALOGUE_PARTITION_DIR for why splitting the work this way is exact.

    Because each region's weights are written as that region finishes, a run rejected by
    null_building_threshold leaves a complete allocation on disk alongside the miss report
    that explains why it was rejected. The rejection is still raised, so nothing downstream
    consumes it by accident.

    Args:
        simulation_outputs_file: Path to the simulation outputs Parquet file
        output_dir: Path to write output parquet files (local or S3)
        aws_profile_name: Optional AWS profile name for S3 access
        catalogue_file_version: Version of catalogue file to use (default 'v4')
        sampling_region_version: Version of sampling regions file to use (default 'v1')
        seed: Seed for the random building-to-geography allocation so identical
            inputs produce identical publications. Each region draws off a seed derived
            from this one, see region_seed(). Pass None for unseeded allocation.
        null_building_threshold: Fraction of unallocated rows tolerated before raising
    """

    # Set up filesystem for local or S3 for output file
    logger.debug(f"Setting up filesystem for output directory: {output_dir}")
    output_dir = setup_fsspec_filesystem(output_dir, aws_profile_name)

    # Stage the catalogue as one partition per sampling region, so the allocation can run a
    # region at a time. Reused if a previous run already staged it.
    partition_dir = partition_catalogue_by_sampling_region(
        output_dir, catalogue_file_version, sampling_region_version
    )

    # Load the simulation outputs' allocation keys. Only these columns take part in the
    # allocation, and the full table runs to well over a thousand columns of results.
    logger.info(f"Reading allocation keys from {simulation_outputs_file}")
    bs_df = pl.read_parquet(
        simulation_outputs_file,
        columns=ALLOCATION_KEYS + ["bldg_id"],
        storage_options=output_dir["storage_options"],
    )

    # Every building must belong to a region the catalogue was staged with, or it can never be
    # drawn. A version mismatch otherwise surfaces only at the miss threshold, after the run.
    check_building_sampling_regions(
        bs_df, staged_region_ids(output_dir, partition_dir), sampling_region_version
    )

    # Allocate one sampling region at a time, keeping only the counts
    logger.info(f"Allocating buildings to geographical units by sampling region (seed={seed})")
    tstart = datetime.datetime.now()
    allocated_rows = 0
    by_stage = dict.fromkeys(FALLBACK_STAGES, 0)
    for region_id, region_partition in iter_sampling_region_partitions(output_dir, partition_dir):
        # Align vacant row join keys with how the buildstock sample labels vacant buildings
        geo_df = coerce_vacant_join_keys(region_partition)
        del region_partition

        # Only this region's buildings can be drawn, so the pools are built from them alone
        bs_region_df = bs_df.filter(pl.col("in.sampling_region_id") == region_id)
        allocated_df, _ = allocate_buildings_to_geography(
            geo_df, bs_region_df, seed=region_seed(seed, region_id), log_stages=False
        )
        del geo_df, bs_region_df

        # Accumulate the counts the miss report needs. The misses themselves are not kept: they
        # are written out with the rest of the region below, and read back from there.
        allocated_rows += allocated_df.height
        for stage, count in stage_counts(allocated_df).items():
            by_stage[stage] += count

        # Add weight column (each row represents one housing unit) and write this region out
        allocated_df = allocated_df.with_columns(pl.lit(1).alias("weight"))
        write_allocated_weights_partition(output_dir, allocated_df, region_id)
        logger.info(f"Allocated sampling region {region_id}: {allocated_df.height:,} rows")
        del allocated_df

    logger.info(
        f"Allocated {allocated_rows:,} rows in "
        f"{(datetime.datetime.now() - tstart).total_seconds():.0f} seconds"
    )

    # Report the ladder rungs across all regions, the same breakdown log_fallback_stages
    # gives for an allocation done in one piece. Stages no row reached are omitted.
    reached = {stage: count for stage, count in by_stage.items() if count}
    for stage, count in reached.items():
        share = count / allocated_rows if allocated_rows else 0.0
        logger.info(f"Fallback stage {stage}: {count} rows ({share:.4%})")

    # Surface catalogue rows that matched no building. Raises if too many did. The misses are
    # streamed back out of the allocated weights cache rather than collected region by region:
    # a sample of few buildings, such as CI's, leaves nearly the whole catalogue unmatched.
    misses = get_cached_allocated_weights(output_dir).filter(pl.col("bldg_id").is_null()).drop("weight")
    report_allocation_misses(
        misses,
        allocated_rows,
        reached,
        output_dir,
        null_building_threshold,
    )

    # Write the building-to-geography foreign key table
    write_foreign_key_table(output_dir)
    logger.info("Completed creating allocated weights artifacts")


def get_cached_allocated_weights(output_dir) -> pl.LazyFrame:
    """Scan the allocated weights cache, which holds one parquet partition per sampling region.

    Args:
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem

    Returns:
        LazyFrame over the whole allocation, one row per housing unit in the catalogue
    """

    # Read the cached allocated weights
    cached_wts_dir = _polars_path(output_dir, ALLOCATED_WEIGHTS_DIR)
    if not output_dir["fs"].glob(f"{cached_wts_dir}/*/*.parquet"):
        raise FileNotFoundError(
            f"Cannot load allocated weights from {cached_wts_dir}, call create_allocated_weights() first."
        )
    # hive_partitioning is off so the region only ever arrives as the column inside the files,
    # rather than also being parsed a second time out of the directory name
    alloc_weights = pl.scan_parquet(
        f"{cached_wts_dir}/*/*.parquet",
        hive_partitioning=False,
        storage_options=output_dir["storage_options"],
    )

    return alloc_weights


# Per-state utility bill columns in the cached simulation outputs, such as
# out.utility_bills.ak_electricity_bill..usd. Under the "Sampling Region" bill scenario every
# building is billed once under the rates of each state in its sampling region, and the
# two-letter code names the state a column was billed under. The bill columns published for a
# single scenario carry no such prefix (out.utility_bills.electricity_bill..usd).
UTILITY_BILL_COL_PREFIX = "out.utility_bills."
STATE_BILL_COL_PATTERN = re.compile(r"^out\.utility_bills\.([a-z]{2})_(.+\.\.usd)$")

# Where the allocated weights joined with their allocated state's bills are cached, hive
# partitioned by upgrade and then by state
ALLOCATED_WEIGHTS_PLUS_BILLS_DIR = "cached_allocated_weights_plus_bills"

# Most housing units joined to their bills, emissions and income at once. The join holds about
# as much memory as it outputs, so in a synthetic test with 18 bill and 130 emissions columns,
# the largest v7 sampling region (5.9M housing units) peaked near 11 GB joined whole and near
# 5.5 GB joined this many rows at a time, which bounds it whatever the size of the region.
BILLS_JOIN_ROWS_PER_SLICE = 1_000_000


def state_utility_bill_columns(columns: Sequence[str]) -> dict[str, dict[str, str]]:
    """Group the per-state utility bill columns of the simulation outputs by state.

    Args:
        columns: Column names of the cached simulation outputs

    Returns:
        Uppercase state code -> {per-state column: the same column without its state code},
        for example {"AK": {"out.utility_bills.ak_total_bill..usd": "out.utility_bills.total_bill..usd"}}.
        Empty when the outputs carry no per-state bill columns.

    Raises:
        ValueError: If the states do not all carry the same set of bill columns
    """

    by_state: dict[str, dict[str, str]] = {}
    for col in columns:
        match = STATE_BILL_COL_PATTERN.match(col)
        if match is None:
            continue
        state, rest = match.groups()
        by_state.setdefault(state.upper(), {})[col] = f"{UTILITY_BILL_COL_PREFIX}{rest}"

    _check_column_groups_match(by_state, "States", "utility bill")
    return by_state


def _check_column_groups_match(groups: dict[str, dict[str, str]], key_desc: str, col_desc: str) -> None:
    """Refuse column groups whose renamed columns differ, since they could not be concatenated.

    Args:
        groups: Key (state, region) -> {source column: renamed column}
        key_desc: What the keys are, for the message, e.g. "States"
        col_desc: What the columns are, for the message, e.g. "utility bill"

    Raises:
        ValueError: If the groups do not all carry the same set of renamed columns
    """

    renamed = {key: set(cols.values()) for key, cols in groups.items()}
    if len({frozenset(cols) for cols in renamed.values()}) > 1:
        first_key = min(renamed)
        odd = {key: sorted(cols ^ renamed[first_key]) for key, cols in renamed.items() if cols != renamed[first_key]}
        raise ValueError(f"{key_desc} carry different sets of {col_desc} columns than {first_key}: {odd}")


def _unpivot_column_groups(
    sim_outs: pl.LazyFrame,
    groups: dict[str, dict[str, str]],
    key_col: str,
    key_dtype: pl.DataType,
    is_presence_col: Callable[[str], bool] | None = None,
) -> pl.LazyFrame:
    """Reshape groups of columns, one group per key, to one row per building and key.

    A building's rows for keys whose presence columns are all null are dropped: the outputs hold
    nulls for the states or regions the building was not run under.

    Args:
        sim_outs: Cached simulation outputs for one upgrade
        groups: Key -> {source column: renamed column}, every key renaming to the same columns
        key_col: Name of the column the key is written to
        key_dtype: Dtype to give the key column
        is_presence_col: Picks, by renamed column name, the columns that are null exactly when
            the building was not run under the key. Defaults to every column. Needed where some
            columns carry values under every key, such as the total emissions, which hold the
            fossil fuel emissions even for regions the building was not run under.

    Returns:
        LazyFrame with bldg_id, key_col and the renamed columns

    Raises:
        ValueError: If is_presence_col picks none of a key's columns
    """

    frames = []
    for key, cols in sorted(groups.items()):
        # Same column order in every frame, so they concatenate
        renames = sorted(cols.items(), key=lambda src_dst: src_dst[1])
        dst_cols = [dst for _, dst in renames]
        presence_cols = [col for col in dst_cols if is_presence_col is None or is_presence_col(col)]
        if not presence_cols:
            raise ValueError(f"None of the {key} columns mark which buildings were run under it: {dst_cols[:10]}")
        frame = sim_outs.select(
            [pl.col("bldg_id"), pl.lit(key).cast(key_dtype).alias(key_col)]
            + [pl.col(src).alias(dst) for src, dst in renames]
        ).filter(pl.any_horizontal(pl.col(presence_cols).is_not_null()))
        frames.append(frame)

    return pl.concat(frames, how="vertical")


def unpivot_state_utility_bills(
    sim_outs: pl.LazyFrame, state_dtype: pl.DataType = pl.String
) -> pl.LazyFrame | None:
    """Reshape the per-state bill columns to one row per building and state it was billed under.

    The simulation outputs hold one set of bill columns per state, for example

        bldg_id | out.utility_bills.ak_total_bill..usd | out.utility_bills.wa_total_bill..usd
        1234    | 1000                                 | 500

    and this returns

        bldg_id | in.state | out.utility_bills.total_bill..usd
        1234    | AK       | 1000
        1234    | WA       | 500

    A building is only billed under the states in its sampling region, so its rows for other
    states, which the outputs hold as nulls, are dropped.

    Args:
        sim_outs: Cached simulation outputs for one upgrade
        state_dtype: Dtype to give in.state, so it matches the allocated weights' column

    Returns:
        LazyFrame with bldg_id, in.state and the bill columns named without their state code,
        or None when the outputs carry no per-state bill columns
    """

    by_state = state_utility_bill_columns(sim_outs.collect_schema().names())
    if not by_state:
        return None

    return _unpivot_column_groups(sim_outs, by_state, "in.state", state_dtype)


# Each housing unit's electricity emissions belong to the Cambium Generation and Emissions
# Assessment (GEA) region of the county it was allocated to, the in.cambium_grid_region of the
# geospatial lookup. That mapping matches
# project_national/housing_characteristics/Generation And Emissions Assessment Region.tsv, keyed
# by county gisjoin rather than ResStock county name (see tests/test_allocated_weights.py, which
# checks the two agree). Counties outside the Cambium footprint (AK, HI) map to "None".
GEA_REGION_COL = "in.cambium_grid_region"
NO_GEA_REGION = "None"

# County gisjoins the catalogue may carry that the geospatial lookup knows under another code,
# mapped to that code: Shannon County, SD was renamed Oglala Lakota County (see
# load_sampling_regions), and Kusilvak Census Area, AK is the former Wade Hampton Census Area.
COUNTY_GISJOIN_ALIASES = {"G4601130": "G4601020", "G0201580": "G0202700"}

# Emissions and emissions reduction columns in the cached simulation outputs, such as
# out.emissions.electricity.lrmer_mid_case_25_miso_central..co2e_kg. Under a "Sampling Region"
# emissions scenario every building is run once under the emissions factors of each GEA region in
# its sampling region, and the scenario name ends in that region's name, lowercased with spaces
# replaced by underscores. The all-fuel totals are calc. columns, e.g.
# calc.emissions.total_with_lrmer_mid_case_25_miso_central..co2e_kg (see fix_all_fuels_emissions).
EMISSIONS_COL_PATTERN = re.compile(r"^(out|calc)\.(emissions|emissions_reduction)\..+\.\.co2e_kg$")
EMISSIONS_COL_SUFFIX = "..co2e_kg"
# The emissions columns that are null for the regions a building was not run under
EMISSIONS_ELECTRICITY_COL_PREFIX = "out.emissions.electricity."


@lru_cache(maxsize=1)
def load_county_gea_regions() -> pl.DataFrame:
    """Map each county gisjoin to its GEA region, from the geospatial lookup.

    Returns:
        DataFrame of in.nhgis_county_gisjoin and in.cambium_grid_region, one row per county,
        including the codes in COUNTY_GISJOIN_ALIASES

    Raises:
        ValueError: If a county takes more than one region in the geospatial lookup
    """

    county_regions = (
        read_geospatial_lookup_file()
        .select(["in.nhgis_county_gisjoin", pl.col(GEA_REGION_COL).cast(pl.String)])
        .unique()
    )
    split = county_regions.filter(pl.col("in.nhgis_county_gisjoin").is_duplicated())
    if split.height > 0:
        raise ValueError(f"Counties span more than one {GEA_REGION_COL} in the geospatial lookup: {split.rows()[:10]}")

    aliases = (
        pl.DataFrame(
            {"in.nhgis_county_gisjoin": list(COUNTY_GISJOIN_ALIASES), "lookup": list(COUNTY_GISJOIN_ALIASES.values())}
        )
        .join(county_regions, left_on="lookup", right_on="in.nhgis_county_gisjoin", how="inner")
        .drop("lookup")
        # Only where the lookup lacks the alias itself
        .join(county_regions, on="in.nhgis_county_gisjoin", how="anti")
    )
    return pl.concat([county_regions, aliases], how="vertical").sort("in.nhgis_county_gisjoin")


def gea_region_emissions_columns(columns: Sequence[str]) -> dict[str, dict[str, str]]:
    """Group the per-GEA-region emissions columns of the simulation outputs by region.

    Args:
        columns: Column names of the cached simulation outputs

    Returns:
        GEA region name -> {per-region column: the same column without the region in its scenario},
        for example {"MISO Central": {"out.emissions.electricity.lrmer_mid_case_25_miso_central..co2e_kg":
        "out.emissions.electricity.lrmer_mid_case_25..co2e_kg"}}. Empty when the outputs carry no
        per-region emissions columns.

    Raises:
        ValueError: If the regions do not all carry the same set of emissions columns
    """

    regions = load_county_gea_regions()[GEA_REGION_COL].unique().to_list()
    # Longest first, so a region whose name ends another's could never claim its columns
    suffixes = sorted(
        ((f"_{region.lower().replace(' ', '_')}", region) for region in regions if region != NO_GEA_REGION),
        key=lambda suffix_region: len(suffix_region[0]),
        reverse=True,
    )

    by_region: dict[str, dict[str, str]] = {}
    for col in columns:
        if not EMISSIONS_COL_PATTERN.match(col):
            continue
        stem = col.removesuffix(EMISSIONS_COL_SUFFIX)
        for suffix, region in suffixes:
            if stem.endswith(suffix):
                by_region.setdefault(region, {})[col] = f"{stem.removesuffix(suffix)}{EMISSIONS_COL_SUFFIX}"
                break

    _check_column_groups_match(by_region, "GEA regions", "emissions")
    return by_region


def unpivot_gea_region_emissions(
    sim_outs: pl.LazyFrame, region_dtype: pl.DataType = pl.String
) -> pl.LazyFrame | None:
    """Reshape the per-GEA-region emissions columns to one row per building and region it was run under.

    The simulation outputs hold one set of emissions columns per region, for example

        bldg_id | out.emissions.electricity.lrmer_mid_case_25_pjm_east..co2e_kg | ..._pjm_west..co2e_kg
        1234    | 3000                                                          | 3500

    and this returns

        bldg_id | in.cambium_grid_region | out.emissions.electricity.lrmer_mid_case_25..co2e_kg
        1234    | PJM East               | 3000
        1234    | PJM West               | 3500

    A building is only run under the regions in its sampling region, so its rows for other
    regions, which the outputs hold as nulls, are dropped.

    Args:
        sim_outs: Cached simulation outputs for one upgrade
        region_dtype: Dtype to give the region column

    Returns:
        LazyFrame with bldg_id, in.cambium_grid_region and the emissions
        columns named without their region, or None when the outputs carry no per-region columns
    """

    by_region = gea_region_emissions_columns(sim_outs.collect_schema().names())
    if not by_region:
        return None

    # Only the electricity emissions depend on the region. The total emissions also carry the
    # fossil fuels, so they are filled in for every region whether or not the building was run under it.
    return _unpivot_column_groups(
        sim_outs,
        by_region,
        GEA_REGION_COL,
        region_dtype,
        is_presence_col=lambda col: col.startswith(EMISSIONS_ELECTRICITY_COL_PREFIX),
    )


def check_allocated_pairs_are_covered(
    alloc_wts: pl.LazyFrame,
    values: pl.DataFrame,
    key_col: str,
    upgrade_id: int,
    key_desc: str,
    values_desc: str,
    verb: str,
) -> None:
    """Refuse an allocation with housing units whose building has no values for their allocated key.

    Checked on the distinct building/key pairs, a narrow pass, before the wide write starts.
    Catalogue rows the fallback ladder could not fill carry no bldg_id (see UNMATCHED_STAGE)
    and so have no building to take values from; they are not checked.

    Args:
        alloc_wts: The allocated weights, carrying bldg_id and key_col
        values: The unpivoted values, one row per building and key
        key_col: The column the pairs are keyed on, e.g. in.state
        upgrade_id: The upgrade the values are for, for the message
        key_desc: What the key is, for the message, e.g. "state"
        values_desc: What the values are, for the message, e.g. "utility bills"
        verb: How a building gets values for a key, for the message, e.g. "billed under"

    Raises:
        ValueError: If any allocated building/key pair has no row in values
    """

    missing = (
        alloc_wts.filter(pl.col("bldg_id").is_not_null())
        .select(["bldg_id", key_col])
        .unique()
        .join(values.lazy().select(["bldg_id", key_col]), on=["bldg_id", key_col], how="anti")
        .collect(engine="streaming")
    )
    if missing.height > 0:
        examples = missing.sort(["bldg_id", key_col]).head(10).rows()
        raise ValueError(
            f"{missing.height} building/{key_desc} pairs in the allocated weights have no {values_desc} in "
            f"the upgrade {upgrade_id} simulation outputs, e.g. (bldg_id, {key_desc}) = {examples}. "
            f"Every building must be {verb} each {key_desc} in its sampling region."
        )


def _with_gea_region(alloc_wts: pl.LazyFrame) -> pl.LazyFrame:
    """Add each housing unit's GEA region, the in.cambium_grid_region of its allocated county."""

    return alloc_wts.join(load_county_gea_regions().lazy(), on="in.nhgis_county_gisjoin", how="left")


def join_gea_region_emissions(alloc_wts: pl.LazyFrame, emissions: pl.DataFrame) -> pl.LazyFrame:
    """Join the emissions of each housing unit's allocated GEA region onto the allocated weights.

    The housing unit's GEA region comes from its allocated county, and the building's emissions
    columns for that region are joined on under the names they would carry for a single region,
    e.g. out.emissions.electricity.lrmer_mid_case_25..co2e_kg. Housing units in counties with no
    GEA region ("None": AK, HI) get null emissions.

    Args:
        alloc_wts: The allocated weights, or any part of them
        emissions: The unpivoted emissions from prepare_gea_region_emissions

    Returns:
        The allocated weights with in.cambium_grid_region and the emissions columns added
    """

    return _with_gea_region(alloc_wts).join(emissions.lazy(), on=["bldg_id", GEA_REGION_COL], how="left")


def prepare_gea_region_emissions(
    alloc_wts: pl.LazyFrame, sim_outs: pl.LazyFrame, upgrade_id: int
) -> pl.DataFrame | None:
    """Unpivot the per-GEA-region emissions and check they cover every allocated housing unit.

    Done once over the whole allocation; join_gea_region_emissions then joins the result onto
    each part of the allocated weights in turn.

    Args:
        alloc_wts: The allocated weights
        sim_outs: Cached simulation outputs for one upgrade
        upgrade_id: The upgrade the outputs are for

    Returns:
        The emissions, one row per building and region it was run under (see
        unpivot_gea_region_emissions), or None when the outputs carry no per-region emissions
        columns or the allocated weights carry no county to place housing units in a region

    Raises:
        ValueError: If an allocated county has no GEA region, or a housing unit was allocated to a
            region its building was not run under
    """

    emissions = unpivot_gea_region_emissions(sim_outs)
    if emissions is None:
        logger.info(
            f"Simulation outputs for upgrade {upgrade_id} carry no per-GEA-region emissions columns "
            "(no 'Sampling Region' emissions scenario); caching the allocated weights without them"
        )
        return None

    alloc_schema = alloc_wts.collect_schema()
    if "in.nhgis_county_gisjoin" not in alloc_schema:
        # The quota sampler's allocation is one row per building with no geography below state
        logger.warning(
            f"Simulation outputs for upgrade {upgrade_id} carry per-GEA-region emissions columns, but "
            "the allocated weights have no in.nhgis_county_gisjoin to place housing units in a region; "
            "caching the allocated weights without emissions"
        )
        return None

    # Place each housing unit in its county's GEA region. Every allocated county must have one,
    # or its housing units would be published with no emissions.
    alloc_wts = _with_gea_region(alloc_wts)
    unmapped = (
        alloc_wts.filter(pl.col(GEA_REGION_COL).is_null())
        .select("in.nhgis_county_gisjoin")
        .unique()
        .collect(engine="streaming")
    )
    if unmapped.height > 0:
        raise ValueError(
            f"{unmapped.height} counties in the allocated weights have no GEA region in "
            f"the geospatial lookup: {sorted(unmapped['in.nhgis_county_gisjoin'].to_list(), key=str)[:10]}"
        )

    emissions = emissions.with_columns(pl.col("bldg_id").cast(alloc_schema["bldg_id"])).collect(engine="streaming")
    emissions_cols = [col for col in emissions.columns if EMISSIONS_COL_PATTERN.match(col)]
    logger.info(
        f"Unpivoted {len(emissions_cols)} emissions columns for {emissions['bldg_id'].n_unique():,} buildings "
        f"across {emissions[GEA_REGION_COL].n_unique()} GEA regions into {emissions.height:,} building/region rows"
    )

    # Housing units in "None" counties are not run under any region's factors, so are not checked
    check_allocated_pairs_are_covered(
        alloc_wts.filter(pl.col(GEA_REGION_COL) != NO_GEA_REGION),
        emissions,
        GEA_REGION_COL,
        upgrade_id,
        key_desc="GEA region",
        values_desc="emissions",
        verb="run under",
    )

    return emissions


def _allocated_weights_files_by_region(output_dir: FsspecOutputDir) -> dict[str, list[str]]:
    """List the allocated weights cache files, by the sampling region whose partition holds them.

    Args:
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem

    Returns:
        Sampling region id -> the paths of its files, in the form polars' scan calls expect

    Raises:
        FileNotFoundError: If the cache holds no files
    """

    cached_wts_dir = _polars_path(output_dir, ALLOCATED_WEIGHTS_DIR)
    on_s3 = isinstance(output_dir["fs"], s3fs.S3FileSystem)
    output_dir["fs"].invalidate_cache()
    by_region: dict[str, list[str]] = {}
    for path in sorted(output_dir["fs"].glob(f"{cached_wts_dir}/{SAMPLING_REGION_PARTITION}=*/*.parquet")):
        partition = path.replace("\\", "/").split("/")[-2]
        region_id = partition.removeprefix(f"{SAMPLING_REGION_PARTITION}=")
        by_region.setdefault(region_id, []).append(f"s3://{path}" if on_s3 and not path.startswith("s3://") else path)
    if not by_region:
        raise FileNotFoundError(
            f"Cannot load allocated weights from {cached_wts_dir}, call create_allocated_weights() first."
        )
    return by_region


def load_represented_income_truth_files(output_dir: FsspecOutputDir) -> tuple[pl.DataFrame, pl.DataFrame]:
    """Load the household income and county income limits truth files, downloading them if absent.

    Args:
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem

    Returns:
        The household income and county income limits, checked and shaped for
        add_represented_income
    """

    tables = []
    for file_name, file_desc in [
        (HOUSEHOLD_INCOME_FILE, "Household income file"),
        (COUNTY_INCOME_LIMITS_FILE, "County income limits file"),
    ]:
        path = _ensure_truth_file(output_dir, file_name, f"{TRUTH_DATA_PREFIX}/{file_name}", file_desc)
        with output_dir["fs"].open(path, "rb") as f:
            tables.append(pl.read_parquet(f))
    return check_household_income(tables[0]), check_county_income_limits(tables[1])


def create_allocated_weights_plus_util_bills_for_upgrade(
    output_dir, upgrade_id, rows_per_slice: int = BILLS_JOIN_ROWS_PER_SLICE
) -> None:
    """Cache the allocated weights joined with the utility bills of each housing unit's allocated state.

    Each building is simulated in only one location, so its energy consumption is the same
    wherever it is allocated. Its utility bills are not: under the "Sampling Region" bill
    scenario the building is billed once under the rates of every state in its sampling region,
    and the simulation outputs carry one set of bill (and bill savings) columns per state, e.g.

        bldg_id | out.utility_bills.ak_total_bill..usd | out.utility_bills.wa_total_bill..usd | ...
        1234    | 1000                                 | 500                                  | ...

    Those columns are unpivoted to one row per building and state (see
    unpivot_state_utility_bills) and joined onto the allocated weights by building and allocated
    state, so every housing unit carries the bills of the state it was allocated to, under the
    names the single-scenario bill columns are published with:

        bldg_id | in.state | in.nhgis_tract_gisjoin | weight | out.utility_bills.total_bill..usd | ...
        1234    | AK       | G0200130000100         | 1      | 1000                              | ...
        1234    | WA       | G5300330001100         | 1      | 500                               | ...

    The bills are per housing unit and are not multiplied by the weight, which is 1 for the
    stratified sampler and a count for the quota sampler; weighting is left to the export, which
    aggregates the weight over the same rows. The bill savings columns are the savings for the
    allocated state too, since the allocation is the same for every upgrade.

    The result is cached under cached_allocated_weights_plus_bills/upgrade=<id>/state=<ST>/ and
    read back with get_allocated_weights_plus_util_bills_for_upgrade(), which recovers upgrade
    and state from the directory names so the export can read one state at a time. Each state
    directory holds a file per sampling region, and one more for each further slice of a
    region over rows_per_slice housing units, as the cache is written a slice of one sampling
    region at a time: polars' streaming join holds about as much memory as it outputs (see
    BILLS_JOIN_ROWS_PER_SLICE), so neither the whole allocation, at one row per housing unit,
    nor its largest regions can be joined in a single pass. Every join is a left join of a
    housing unit's own row, so where the slices fall does not change the result.

    Allocated rows with no building (catalogue rows the fallback ladder could not fill) are left
    out of the cache: they have no bills, emissions or simulation outputs, and the export would
    drop them anyway. A slice, or a whole sampling region, with no building in it writes no files,
    so slice numbers in the file names can skip.

    A run without per-state bill columns (no "Sampling Region" bill scenario) is cached without
    bills, with a warning, so the rest of the export can still run.

    Emissions are handled the same way, keyed on the Cambium GEA region of the housing unit's
    allocated county instead of its state: see join_gea_region_emissions. Those housing units
    also carry in.cambium_grid_region.

    Each housing unit also carries its household's income (household_income) and the income
    bins it falls in, joined on by household_id from the household income truth file: see
    represented_income.add_represented_income.

    Args:
        output_dir: Dictionary containing filesystem info from setup_fsspec_filesystem
        upgrade_id: The upgrade whose simulation outputs supply the bills and emissions
        rows_per_slice: Most housing units joined at once

    Raises:
        ValueError: If a housing unit was allocated to a state its building was not billed under,
            or to a GEA region its building was not run under, or an occupied housing unit has
            no household income
    """

    logger.info(f"Creating allocated weights plus bills for upgrade {upgrade_id}")
    tstart = datetime.datetime.now()

    # Read the cached simulation results
    sim_outs = get_cached_simulation_outputs_for_upgrade(output_dir, upgrade_id)

    # Read the cached allocated weights. Kept lazy: at one row per housing unit this is
    # around 18 GB in memory. Only narrow passes are made over the whole of it, for the checks;
    # the joins are done one sampling region at a time below. The upgrade id is not added as a
    # column, it is read back off the upgrade= directory.
    #
    # Catalogue rows the fallback ladder could not fill (see UNMATCHED_STAGE) carry no bldg_id,
    # so there are no bills, emissions or simulation outputs to give them, and the export drops
    # them before publishing anything (aggregate_allocated_weights_to_geography). They are left
    # out of this cache, and out of the checks below, rather than joined and written for every
    # upgrade only to be dropped: a sample of few buildings, such as CI's, leaves nearly the
    # whole catalogue unmatched. allocation_miss_report.parquet still lists them.
    all_alloc_wts = get_cached_allocated_weights(output_dir)
    alloc_wts = all_alloc_wts.filter(pl.col("bldg_id").is_not_null())
    alloc_schema = alloc_wts.collect_schema()
    row_counts = all_alloc_wts.select(
        pl.len().alias("all"), pl.col("bldg_id").is_not_null().sum().alias("matched")
    ).collect(engine="streaming").row(0, named=True)
    matched_rows = row_counts["matched"]
    if matched_rows == 0:
        raise ValueError(
            f"None of the {row_counts['all']:,} allocated rows has a building, so there is nothing to publish "
            f"for upgrade {upgrade_id}; see allocation_miss_report.parquet"
        )
    if matched_rows < row_counts["all"]:
        logger.info(
            f"Leaving {row_counts['all'] - matched_rows:,} of {row_counts['all']:,} allocated rows with no "
            "building out of the allocated weights plus bills"
        )

    # Unpivot the per-state bill columns to one row per building and state. Small enough to
    # collect: one row per building per state in its sampling region.
    bills = unpivot_state_utility_bills(sim_outs, state_dtype=alloc_schema["in.state"])
    if bills is None:
        logger.warning(
            f"Simulation outputs for upgrade {upgrade_id} carry no per-state utility bill columns "
            "(no 'Sampling Region' bill scenario); caching the allocated weights without bills"
        )
    else:
        bills = bills.with_columns(pl.col("bldg_id").cast(alloc_schema["bldg_id"])).collect(engine="streaming")
        bill_cols = [col for col in bills.columns if col.startswith(UTILITY_BILL_COL_PREFIX)]
        logger.info(
            f"Unpivoted {len(bill_cols)} utility bill columns for {bills['bldg_id'].n_unique():,} buildings "
            f"across {bills['in.state'].n_unique()} states into {bills.height:,} building/state rows"
        )

        # Every building must have been billed under the state each of its housing units was
        # allocated to, or that housing unit would be published with no bills
        check_allocated_pairs_are_covered(
            alloc_wts,
            bills,
            "in.state",
            upgrade_id,
            key_desc="state",
            values_desc="utility bills",
            verb="billed under",
        )

    # And the emissions of each housing unit's allocated county's GEA region
    emissions = prepare_gea_region_emissions(alloc_wts, sim_outs, upgrade_id)

    # And the income of the household each housing unit holds, binned as the housing
    # characteristics bin it, so the export can publish the income of the households a building
    # represents rather than the one it was simulated with. See represented_income. The quota
    # sampler's allocated weights carry no catalogue households, so there is nothing to join.
    if "household_id" in alloc_schema:
        household_income, county_income_limits = load_represented_income_truth_files(output_dir)
        check_represented_income_coverage(add_represented_income(alloc_wts, household_income, county_income_limits))
    else:
        household_income = county_income_limits = None
        logger.warning(
            "The allocated weights carry no household_id (not allocated to catalogue households); "
            "caching them without represented income, so the simulated income is published"
        )

    # Where the results will be cached
    alloc_wts_bills_dir = _polars_path(output_dir, ALLOCATED_WEIGHTS_PLUS_BILLS_DIR, f"upgrade={upgrade_id}")

    # Write to parquet, hive partitioned on upgrade and state to make later processing faster.
    # The upgrade and state columns are recovered from the directory names on read.
    logger.info(f"Caching allocated weights plus bills for upgrade {upgrade_id} to: {alloc_wts_bills_dir}")

    def state_file_path(region_id: str, slice_num: int, args) -> str:
        state_abbv = args.partition_keys.row(0)[0]
        slice_suffix = "" if slice_num == 0 else f"_slice{slice_num}"
        return (
            f"state={state_abbv}/"
            f"cached_allocated_weights_plus_bills_upgrade{upgrade_id}_{state_abbv}_region{region_id}"
            f"{slice_suffix}{_file_index_suffix(args.index_in_partition)}.parquet"
        )

    # A state can be written as several files, so files left by an earlier write would be read
    # back alongside the new ones
    output_dir["fs"].invalidate_cache()
    if output_dir["fs"].exists(alloc_wts_bills_dir):
        output_dir["fs"].rm(alloc_wts_bills_dir, recursive=True)
        output_dir["fs"].invalidate_cache()

    # One sampling region at a time, and a large region in slices of rows_per_slice housing
    # units, so only that many rows are joined and held at once. A region can span states, so
    # each slice is still partitioned by state.
    files_by_region = _allocated_weights_files_by_region(output_dir)
    for i, (region_id, region_files) in enumerate(sorted(files_by_region.items()), start=1):
        region_scan = pl.scan_parquet(
            region_files, hive_partitioning=False, storage_options=output_dir["storage_options"]
        )
        region_rows = region_scan.select(pl.len()).collect().item()
        for slice_num, offset in enumerate(range(0, region_rows, rows_per_slice)):
            # Sliced before the rows with no building are filtered out, so the slice is pushed
            # into the parquet scan and reads only its own row groups; filtered first, every
            # slice would read the region from its start. A slice left empty writes no files.
            slice_wts = region_scan.slice(offset, rows_per_slice).filter(pl.col("bldg_id").is_not_null())
            if bills is not None:
                # The allocated state's bills onto each housing unit
                slice_wts = slice_wts.join(bills.lazy(), on=["bldg_id", "in.state"], how="left")
            if emissions is not None:
                slice_wts = join_gea_region_emissions(slice_wts, emissions)
            if household_income is not None:
                slice_wts = add_represented_income(slice_wts, household_income, county_income_limits)

            slice_wts.sink_parquet(
                pl.PartitionBy(
                    f"{alloc_wts_bills_dir}/",
                    key="in.state",
                    include_key=True,
                    file_path_provider=partial(state_file_path, region_id, slice_num),
                ),
                compression="zstd",
                storage_options=output_dir["storage_options"],
                mkdir=True,
            )
        if i % 20 == 0 or i == len(files_by_region):
            logger.info(f"Cached allocated weights plus bills for {i} of {len(files_by_region)} sampling regions")
    # Every join above is a left join on a unique key, so the cache holds one row per allocated
    # row that has a building
    check_partitioned_row_count(
        output_dir,
        f"{alloc_wts_bills_dir}/*/*.parquet",
        matched_rows,
        f"allocated weights plus bills for upgrade {upgrade_id}",
    )
    logger.info(
        f"Cached allocated weights plus bills for upgrade {upgrade_id} in "
        f"{(datetime.datetime.now() - tstart).total_seconds():.0f} seconds"
    )


def get_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id) -> pl.LazyFrame:
    """
    Get the allocated weights plus utility bills for a specific upgrade.
    Files must have already been written to disk
    by calling create_allocated_weights_plus_util_bills_for_upgrade().

    Parameters:
    output_dir (dict): Dictionary containing the output directory information.
    upgrade_id (int): The ID of the upgrade.

    Returns:
    pl.LazyFrame: A long (~120M rows) Polars LazyFrame containing the allocated weights plus utility bills.
    """

    # Check if the allocated weights plus bills directory exists for the given upgrade
    alloc_wts_bills_dir = f"{output_dir['fs_path']}/{ALLOCATED_WEIGHTS_PLUS_BILLS_DIR}/upgrade={upgrade_id}"
    if isinstance(output_dir["fs"], s3fs.S3FileSystem):
        alloc_wts_bills_dir = f"s3://{alloc_wts_bills_dir}"
    if not output_dir["fs"].exists(alloc_wts_bills_dir):
        logger.error(f"Allocated weights plus bills directory does not exist: {alloc_wts_bills_dir}")
        raise FileNotFoundError(
            f"Cannot load allocated weights plus bills for upgrade {upgrade_id} from "
            f"{alloc_wts_bills_dir}, call create_allocated_weights_plus_util_bills_for_upgrade() first."
        )

    # Find the existing parquet files
    state_pqts = []
    pqt_glob = f"{alloc_wts_bills_dir}/**/cached_allocated_weights_plus_bills_*.parquet"
    for p in output_dir["fs"].glob(pqt_glob):
        if isinstance(output_dir["fs"], s3fs.S3FileSystem):
            state_pqts.append(f"s3://{p}")
        else:
            state_pqts.append(p)
    if state_pqts:
        logger.info(f"Reloading allocated weights plus bills from: {alloc_wts_bills_dir}")
    else:
        logger.error(f"No cached parquet files were found in {alloc_wts_bills_dir}")
        raise FileNotFoundError(
            f"Cannot load allocated weights plus bills for upgrade {upgrade_id} from "
            f"{alloc_wts_bills_dir}, call create_allocated_weights_plus_util_bills_for_upgrade() first."
        )

    # Scan and return existing parquet files as a LazyFrame
    alloc_wts = pl.scan_parquet(state_pqts, hive_partitioning=True, storage_options=output_dir["storage_options"])

    return alloc_wts
