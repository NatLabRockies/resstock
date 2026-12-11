"""Tests for the building-to-geography allocation in resstockpostproc.allocated_weights."""

import json
from pathlib import Path

import polars as pl
import pytest

from resstockpostproc.allocated_weights import (
    GEA_REGION_COL,
    STAGING_ASSIGNED_FILE,
    batch_regions_by_rows,
    create_allocated_weights_plus_util_bills_for_upgrade,
    gea_region_emissions_columns,
    get_allocated_weights_plus_util_bills_for_upgrade,
    load_county_gea_regions,
    state_utility_bill_columns,
    unpivot_gea_region_emissions,
    unpivot_state_utility_bills,
    allocate_buildings_to_geography,
    check_allocation_misses,
    check_partitioned_row_count,
    coerce_vacant_join_keys,
    create_allocated_weights,
    get_cached_allocated_weights,
    iter_sampling_region_partitions,
    load_sampling_regions,
    partition_catalogue_by_sampling_region,
    region_seed,
    sampling_region_key_columns,
    stage_counts,
    write_allocated_weights,
)
from resstockpostproc.utils import setup_fsspec_filesystem

# Three cells with pools of different sizes, keyed only by sampling region since the other
# characteristics are held constant across the synthetic frame
CELL_POOLS = {"1": [10, 11, 12, 13], "2": [20, 21], "3": [30, 31, 32, 33, 34, 35, 36, 37]}

ROWS_PER_CELL = 100_000


def make_bs_df() -> pl.DataFrame:
    buildings = [b for pool in CELL_POOLS.values() for b in pool]
    regions = [region for region, pool in CELL_POOLS.items() for _ in pool]
    return pl.DataFrame(
        {
            "bldg_id": buildings,
            "in.sampling_region_id": regions,
            "in.tenure": "Owner",
            "in.vacancy_status": "Occupied",
            "in.geometry_building_type_recs": "Single-Family Detached",
            "in.vintage": "1980s",
            "in.heating_fuel": "Natural Gas",
            "in.federal_poverty_level": "400%+",
        }
    )


def make_geo_df(rows_per_cell: int = ROWS_PER_CELL) -> pl.DataFrame:
    regions = [region for region in CELL_POOLS for _ in range(rows_per_cell)]
    return pl.DataFrame(
        {
            "in.sampling_region_id": regions,
            "in.tenure": "Owner",
            "in.vacancy_status": "Occupied",
            "in.geometry_building_type_recs": "Single-Family Detached",
            "in.vintage": "1980s",
            "in.heating_fuel": "Natural Gas",
            "in.federal_poverty_level": "400%+",
            "in.nhgis_tract_gisjoin": "G0100010000100",
            "in.nhgis_puma_gisjoin": "G01000100",
        }
    )


def test_draws_cover_each_pool_uniformly():
    allocated_df, _ = allocate_buildings_to_geography(make_geo_df(), make_bs_df(), seed=7)

    assert allocated_df.height == ROWS_PER_CELL * len(CELL_POOLS)
    assert allocated_df["bldg_id"].null_count() == 0

    for region, pool in CELL_POOLS.items():
        drawn = allocated_df.filter(pl.col("in.sampling_region_id") == region)["bldg_id"]
        assert set(drawn.unique().to_list()) == set(pool), f"cell {region} did not use its pool"

        shares = drawn.value_counts(normalize=True)["proportion"].to_list()
        worst = max(abs(share - 1 / len(pool)) for share in shares)
        # 100k draws over a pool of at most 8 puts the standard error near 0.0015
        assert worst < 0.01, f"cell {region} draws are not uniform, worst deviation {worst}"


def test_seed_controls_the_draw():
    geo_df, bs_df = make_geo_df(rows_per_cell=1_000), make_bs_df()

    first = allocate_buildings_to_geography(geo_df, bs_df, seed=7)[0]["bldg_id"]
    repeat = allocate_buildings_to_geography(geo_df, bs_df, seed=7)[0]["bldg_id"]
    other = allocate_buildings_to_geography(geo_df, bs_df, seed=8)[0]["bldg_id"]

    assert first.to_list() == repeat.to_list()
    assert first.to_list() != other.to_list()


def _vacant_bs_df() -> pl.DataFrame:
    """The synthetic sample plus two vacant buildings, one gas and one electric."""
    return pl.concat(
        [
            make_bs_df(),
            pl.DataFrame(
                {
                    "bldg_id": [40, 41],
                    "in.sampling_region_id": ["1", "1"],
                    "in.tenure": "Not Available",
                    "in.vacancy_status": "Vacant",
                    "in.geometry_building_type_recs": "Single-Family Detached",
                    "in.vintage": "1980s",
                    "in.heating_fuel": ["Natural Gas", "Electricity"],
                    "in.federal_poverty_level": "Not Available",
                }
            ),
        ]
    )


def _vacant_geo_df(heating_fuel: str | None) -> pl.DataFrame:
    """Region 1's rows made vacant, carrying the given heating fuel or none."""
    is_cell_one = pl.col("in.sampling_region_id") == "1"
    return make_geo_df(rows_per_cell=1_000).with_columns(
        pl.when(is_cell_one)
        .then(pl.lit("Vacant"))
        .otherwise(pl.col("in.vacancy_status"))
        .alias("in.vacancy_status"),
        pl.when(is_cell_one)
        .then(pl.lit(heating_fuel, dtype=pl.Utf8))
        .otherwise(pl.col("in.heating_fuel"))
        .alias("in.heating_fuel"),
        # The catalogue never models tenure or poverty level for a vacant unit
        pl.when(is_cell_one).then(None).otherwise(pl.col("in.tenure")).alias("in.tenure"),
        pl.when(is_cell_one)
        .then(None)
        .otherwise(pl.col("in.federal_poverty_level"))
        .alias("in.federal_poverty_level"),
    )


def test_vacant_rows_match_on_their_heating_fuel():
    """A vacant row carrying a fuel draws only from the vacant buildings that share it."""
    geo_df = coerce_vacant_join_keys(_vacant_geo_df("Electricity"))

    allocated_df, _ = allocate_buildings_to_geography(geo_df, _vacant_bs_df(), seed=7)

    vacant = allocated_df.filter(pl.col("in.vacancy_status") == "Vacant")
    assert vacant.height == 1_000
    assert vacant["bldg_id"].null_count() == 0
    # Building 41 is the electric one; 40 burns gas and must not be drawn
    assert set(vacant["bldg_id"].unique().to_list()) == {41}
    assert vacant["fallback_stage"].unique().to_list() == ["matched_full"]


def test_giving_the_vacant_rows_a_fuel_leaves_the_occupied_allocation_alone():
    """The occupied draw is unchanged by what the catalogue's vacant rows carry."""
    bs_df = _vacant_bs_df()

    with_fuel = allocate_buildings_to_geography(
        coerce_vacant_join_keys(_vacant_geo_df("Electricity")), bs_df, seed=7
    )[0]
    without_fuel = allocate_buildings_to_geography(
        coerce_vacant_join_keys(_vacant_geo_df(None)), bs_df, seed=7
    )[0]

    def occupied(frame: pl.DataFrame) -> list:
        return frame.filter(pl.col("in.vacancy_status") == "Occupied")["bldg_id"].to_list()

    assert occupied(with_fuel) == occupied(without_fuel)
    assert len(occupied(with_fuel)) == 2_000


def test_vacant_rows_without_a_fuel_draw_across_fuels():
    """A catalogue that leaves the fuel null still places its vacant rows, over both fuels."""
    geo_df = coerce_vacant_join_keys(_vacant_geo_df(None))

    allocated_df, _ = allocate_buildings_to_geography(geo_df, _vacant_bs_df(), seed=7)

    vacant = allocated_df.filter(pl.col("in.vacancy_status") == "Vacant")
    assert vacant.height == 1_000
    assert vacant["bldg_id"].null_count() == 0
    assert set(vacant["bldg_id"].unique().to_list()) == {40, 41}


def test_unmatched_rows_raise_above_the_threshold():
    bs_df = make_bs_df().filter(pl.col("in.sampling_region_id") != "3")
    allocated_df, _ = allocate_buildings_to_geography(make_geo_df(rows_per_cell=1_000), bs_df, seed=7)

    misses = allocated_df.filter(pl.col("bldg_id").is_null())
    assert misses.height == 1_000

    assert check_allocation_misses(allocated_df, null_building_threshold=0.5).height == 1_000
    with pytest.raises(ValueError, match="found no matching building"):
        check_allocation_misses(allocated_df, null_building_threshold=0.005)


# Buildings for the ladder cases: the wealthy 1980s shelf and the poorer 1960s shelf, both on
# natural gas, so a row only reaches the second shelf once federal poverty level is released
LADDER_POOLS = {
    ("1980s", "400%+"): [1, 2, 3],
    ("1960s", "100-150%"): [4, 5, 6],
}

# One catalogue row per ladder stage, each labelled with the stage it should reach
LADDER_ROWS = {
    "matched_full": {"in.vintage": "1980s", "in.federal_poverty_level": "400%+", "in.heating_fuel": "Natural Gas"},
    "relaxed_vintage": {"in.vintage": "1900s", "in.federal_poverty_level": "400%+", "in.heating_fuel": "Natural Gas"},
    "relaxed_vintage_fpl": {
        "in.vintage": "1900s",
        "in.federal_poverty_level": "0-100%",
        "in.heating_fuel": "Natural Gas",
    },
    # No building burns fuel oil and the ladder never releases heating fuel
    "unmatched": {"in.vintage": "1900s", "in.federal_poverty_level": "0-100%", "in.heating_fuel": "Fuel Oil"},
}

ROWS_PER_STAGE = 200


def make_ladder_bs_df() -> pl.DataFrame:
    return pl.DataFrame(
        {
            "bldg_id": [b for pool in LADDER_POOLS.values() for b in pool],
            "in.vintage": [vintage for (vintage, _), pool in LADDER_POOLS.items() for _ in pool],
            "in.federal_poverty_level": [fpl for (_, fpl), pool in LADDER_POOLS.items() for _ in pool],
            "in.sampling_region_id": "1",
            "in.tenure": "Owner",
            "in.vacancy_status": "Occupied",
            "in.geometry_building_type_recs": "Single-Family Detached",
            "in.heating_fuel": "Natural Gas",
        }
    )


def make_ladder_geo_df(rows_per_stage: int = ROWS_PER_STAGE) -> pl.DataFrame:
    return pl.DataFrame(
        {
            "expected_stage": [stage for stage in LADDER_ROWS for _ in range(rows_per_stage)],
            "in.vintage": [row["in.vintage"] for row in LADDER_ROWS.values() for _ in range(rows_per_stage)],
            "in.federal_poverty_level": [
                row["in.federal_poverty_level"] for row in LADDER_ROWS.values() for _ in range(rows_per_stage)
            ],
            "in.heating_fuel": [
                row["in.heating_fuel"] for row in LADDER_ROWS.values() for _ in range(rows_per_stage)
            ],
            "in.sampling_region_id": "1",
            "in.tenure": "Owner",
            "in.vacancy_status": "Occupied",
            "in.geometry_building_type_recs": "Single-Family Detached",
            "in.nhgis_tract_gisjoin": "G0100010000100",
            "in.nhgis_puma_gisjoin": "G01000100",
        }
    )


def test_ladder_fills_rows_at_the_stage_that_can_reach_them():
    allocated_df, _ = allocate_buildings_to_geography(make_ladder_geo_df(), make_ladder_bs_df(), seed=7)

    assert allocated_df.height == ROWS_PER_STAGE * len(LADDER_ROWS)
    for expected_stage in LADDER_ROWS:
        reached = allocated_df.filter(pl.col("expected_stage") == expected_stage)["fallback_stage"]
        assert reached.unique().to_list() == [expected_stage]

    # A released key widens the pool rather than picking a fixed stand-in
    full = allocated_df.filter(pl.col("fallback_stage") == "matched_full")["bldg_id"]
    assert set(full.unique().to_list()) == set(LADDER_POOLS[("1980s", "400%+")])

    vintage_only = allocated_df.filter(pl.col("fallback_stage") == "relaxed_vintage")["bldg_id"]
    assert set(vintage_only.unique().to_list()) == set(LADDER_POOLS[("1980s", "400%+")])

    both_released = allocated_df.filter(pl.col("fallback_stage") == "relaxed_vintage_fpl")["bldg_id"]
    assert set(both_released.unique().to_list()) == {b for pool in LADDER_POOLS.values() for b in pool}

    unmatched = allocated_df.filter(pl.col("fallback_stage") == "unmatched")
    assert unmatched.height == ROWS_PER_STAGE
    assert unmatched["bldg_id"].null_count() == ROWS_PER_STAGE

    assert stage_counts(allocated_df) == dict.fromkeys(LADDER_ROWS, ROWS_PER_STAGE)


def test_rows_the_ladder_cannot_fill_reach_the_miss_report_with_their_stage():
    allocated_df, _ = allocate_buildings_to_geography(make_ladder_geo_df(), make_ladder_bs_df(), seed=7)

    misses = check_allocation_misses(allocated_df, null_building_threshold=0.5)

    assert misses.height == ROWS_PER_STAGE
    assert misses["fallback_stage"].unique().to_list() == ["unmatched"]
    assert misses["in.heating_fuel"].unique().to_list() == ["Fuel Oil"]

    # The threshold judges the residue the ladder left, a quarter of the frame here
    with pytest.raises(ValueError, match="after releasing vintage and federal poverty level"):
        check_allocation_misses(allocated_df, null_building_threshold=0.2)


def test_ladder_draws_are_reproducible_under_the_seed():
    geo_df, bs_df = make_ladder_geo_df(), make_ladder_bs_df()

    first = allocate_buildings_to_geography(geo_df, bs_df, seed=7)[0]
    repeat = allocate_buildings_to_geography(geo_df, bs_df, seed=7)[0]
    other = allocate_buildings_to_geography(geo_df, bs_df, seed=8)[0]

    assert first["bldg_id"].to_list() == repeat["bldg_id"].to_list()
    assert first["fallback_stage"].to_list() == repeat["fallback_stage"].to_list()
    assert first["bldg_id"].to_list() != other["bldg_id"].to_list()
    # The stage a row reaches is set by the keys, not by the draw
    assert first["fallback_stage"].to_list() == other["fallback_stage"].to_list()


def test_allocating_region_by_region_matches_allocating_in_one_pass():
    """The national catalogue is allocated a sampling region at a time to bound memory.

    That is only sound because in.sampling_region_id is an allocation key the ladder never
    releases, so splitting the catalogue on it cannot change which shelf a row reaches.
    """

    geo_df, bs_df = make_geo_df(rows_per_cell=1_000), make_bs_df()

    whole = allocate_buildings_to_geography(geo_df, bs_df, seed=7)[0]
    by_region = pl.concat(
        [
            allocate_buildings_to_geography(
                geo_df.filter(pl.col("in.sampling_region_id") == region),
                bs_df.filter(pl.col("in.sampling_region_id") == region),
                seed=region_seed(7, region),
            )[0]
            for region in CELL_POOLS
        ],
        how="vertical",
    )

    assert by_region.height == whole.height
    assert stage_counts(by_region) == stage_counts(whole)
    # Every row still draws from its own region's pool, whichever way the work was divided
    for region, pool in CELL_POOLS.items():
        drawn = by_region.filter(pl.col("in.sampling_region_id") == region)["bldg_id"]
        assert set(drawn.unique().to_list()) == set(pool)


def test_region_seed_is_reproducible_and_specific_to_the_region():
    assert region_seed(42, "34") == region_seed(42, "34")
    assert region_seed(42, "34") != region_seed(42, "35")
    assert region_seed(42, "34") != region_seed(43, "34")
    assert region_seed(None, "34") is None


def test_allocation_of_a_region_does_not_depend_on_when_it_is_allocated():
    """Per-region seeding is what makes the allocation independent of the chunking order."""

    geo_df, bs_df = make_geo_df(rows_per_cell=1_000), make_bs_df()

    def allocate(region):
        return allocate_buildings_to_geography(
            geo_df.filter(pl.col("in.sampling_region_id") == region),
            bs_df.filter(pl.col("in.sampling_region_id") == region),
            seed=region_seed(7, region),
        )[0]["bldg_id"].to_list()

    forwards = {region: allocate(region) for region in CELL_POOLS}
    backwards = {region: allocate(region) for region in reversed(list(CELL_POOLS))}

    assert forwards == backwards


# A catalogue small enough to write to disk, covering both the county-based regions used for
# most of the country and the CEC climate zone regions California is assigned through
CATALOGUE_ROWS = {
    "G0100010000100": {"county": "G0100010", "region": "7"},
    "G0100010000200": {"county": "G0100010", "region": "7"},
    "G3600610000100": {"county": "G3600610", "region": "12"},
    # A California tract, in no county-based region, reaching 101 via CEC3
    "G0600010000100": {"county": "G0600010", "region": "101"},
}


def write_catalogue_files(output_path, rows_per_tract: int = 3) -> None:
    """Stage a small catalogue and its lookups, so nothing is downloaded from S3."""

    tracts = [tract for tract in CATALOGUE_ROWS for _ in range(rows_per_tract)]
    pl.DataFrame(
        {
            "tract_gisjoin": tracts,
            "puma_gisjoin": [f"{tract[:8]}0" for tract in tracts],
            "household_id": [str(i) for i in range(len(tracts))],
            "Tenure": "Owner",
            "Vacancy Status": "Occupied",
            "Geometry Building Type RECS": "Single-Family Detached",
            "Vintage": "1980s",
            "Heating Fuel": "Natural Gas",
            "Federal Poverty Level": "400%+",
        }
    ).write_parquet(output_path / "pums_2019_5yrs_acs_catalogue_test.parquet")

    pl.DataFrame(
        {"FIPS Code": [1, 36, 6], "State Code": ["AL", "NY", "CA"]}
    ).write_csv(output_path / "state_region_division_table.csv")

    # California's counties are deliberately absent, so those tracts fall through to CEC
    (output_path / "sampling_regions_test.json").write_text(
        json.dumps({"G0100010": 7, "G3600610": 12})
    )
    (output_path / "cec_cz_by_tract_2010_lkup.json").write_text(
        json.dumps({"G0600010000100": "CEC3"})
    )


def test_catalogue_partitions_round_trip_through_the_sampling_region_cache(tmp_path):
    write_catalogue_files(tmp_path)
    output_dir = setup_fsspec_filesystem(str(tmp_path))

    partition_dir = partition_catalogue_by_sampling_region(
        output_dir, catalogue_file_version="test", sampling_region_version="test"
    )
    partitions = dict(iter_sampling_region_partitions(output_dir, partition_dir))

    expected = {row["region"] for row in CATALOGUE_ROWS.values()}
    assert set(partitions) == expected
    assert sum(df.height for df in partitions.values()) == len(CATALOGUE_ROWS) * 3

    # Each partition holds exactly the tracts assigned to that region, and says so in its rows
    for region, df in partitions.items():
        assert df["in.sampling_region_id"].unique().to_list() == [region]
        assert set(df["in.nhgis_tract_gisjoin"].unique().to_list()) == {
            tract for tract, row in CATALOGUE_ROWS.items() if row["region"] == region
        }

    # The derived geography columns survive the round trip
    alabama = partitions["7"]
    assert alabama["in.nhgis_county_gisjoin"].unique().to_list() == ["G0100010"]
    assert alabama["in.state"].unique().to_list() == ["AL"]


def test_a_region_staged_as_several_files_keeps_every_catalogue_row(tmp_path, monkeypatch):
    split_every_partition_row_by_row(monkeypatch)
    write_catalogue_files(tmp_path)
    output_dir = setup_fsspec_filesystem(str(tmp_path))

    partition_dir = partition_catalogue_by_sampling_region(
        output_dir, catalogue_file_version="test", sampling_region_version="test"
    )
    partitions = dict(iter_sampling_region_partitions(output_dir, partition_dir))

    assert sum(df.height for df in partitions.values()) == len(CATALOGUE_ROWS) * 3
    # One file per row, each under its own name
    region_files = list((tmp_path / "cached_catalogue_by_sampling_region" / "sampling_region=7").iterdir())
    assert len(region_files) == partitions["7"].height > 1


def test_regions_are_batched_into_passes_under_the_row_limit():
    region_rows = {"1": 4, "2": 3, "3": 5, "4": 1, "5": 12}

    passes = batch_regions_by_rows(region_rows, max_rows=8)

    # In id order, filling each pass until the next region would take it over the limit; a
    # region over the limit on its own still gets a pass, as regions cannot be split
    assert passes == [["1", "2"], ["3", "4"], ["5"]]
    assert batch_regions_by_rows(region_rows, max_rows=100) == [["1", "2", "3", "4", "5"]]
    assert batch_regions_by_rows({}, max_rows=8) == []


def test_catalogue_staged_over_several_passes_matches_one_pass(tmp_path):
    one_pass_path, several_passes_path = tmp_path / "one", tmp_path / "several"
    staged = {}
    for path, rows_per_pass in ((one_pass_path, 10_000), (several_passes_path, 1)):
        path.mkdir()
        write_catalogue_files(path)
        output_dir = setup_fsspec_filesystem(str(path))
        partition_dir = partition_catalogue_by_sampling_region(
            output_dir, catalogue_file_version="test", sampling_region_version="test", rows_per_pass=rows_per_pass
        )
        staged[path] = {
            region: df.sort("household_id") for region, df in iter_sampling_region_partitions(output_dir, partition_dir)
        }
        # The intermediate file with every region in it is gone once staging is done
        assert not (path / "cached_catalogue_by_sampling_region" / STAGING_ASSIGNED_FILE).exists()

    # A one-row limit gives every region a pass of its own, and the partitions come out the same
    assert staged[one_pass_path].keys() == staged[several_passes_path].keys() == {"7", "12", "101"}
    for region, df in staged[one_pass_path].items():
        assert df.equals(staged[several_passes_path][region])


def write_region_7_simulation_outputs(output_path) -> str:
    """Write simulation outputs whose two buildings both sit in sampling region 7."""

    path = output_path / "simulation_outputs.parquet"
    pl.DataFrame(
        {
            "bldg_id": [1, 2],
            "in.sampling_region_id": "7",
            "in.tenure": "Owner",
            "in.vacancy_status": "Occupied",
            "in.geometry_building_type_recs": "Single-Family Detached",
            "in.vintage": "1980s",
            "in.heating_fuel": "Natural Gas",
            "in.federal_poverty_level": "400%+",
        }
    ).write_parquet(path)

    return str(path)


def test_the_miss_report_is_read_back_from_the_allocated_weights(tmp_path):
    write_catalogue_files(tmp_path)
    sim_outs = write_region_7_simulation_outputs(tmp_path)
    kwargs = {"catalogue_file_version": "test", "sampling_region_version": "test"}

    # Regions 12 and 101 have no buildings, so their 6 of the 12 catalogue rows go unmatched
    create_allocated_weights(sim_outs, str(tmp_path), null_building_threshold=0.6, **kwargs)

    allocated = get_cached_allocated_weights(setup_fsspec_filesystem(str(tmp_path))).collect()
    report = pl.read_parquet(tmp_path / "allocation_miss_report.parquet")
    assert report.height == 6
    assert report["bldg_id"].null_count() == 6
    assert set(report["in.sampling_region_id"].unique().to_list()) == {"12", "101"}
    assert report["fallback_stage"].unique().to_list() == ["unmatched"]
    # The report has the allocation's columns, less the weight the cache adds
    assert report.columns == [col for col in allocated.columns if col != "weight"]

    # Above the threshold the run is rejected, with the report still written to explain why
    (tmp_path / "allocation_miss_report.parquet").unlink()
    with pytest.raises(ValueError, match=r"Affected sampling regions: \['101', '12'\]"):
        create_allocated_weights(sim_outs, str(tmp_path), null_building_threshold=0.4, **kwargs)
    assert pl.read_parquet(tmp_path / "allocation_miss_report.parquet").height == 6


def test_cell_keyed_sampling_regions_join_on_county_and_puma_and_skip_cec(tmp_path):
    # v5/v6: regions keyed by County x PUMA cell, California included, so the CEC lookup is not read
    write_catalogue_files(tmp_path)
    (tmp_path / "cec_cz_by_tract_2010_lkup.json").unlink()
    cells = {"G0100010|G01000100": 10601, "G3600610|G36006100": 360501, "G0600010|G06000100": 60801}
    (tmp_path / "sampling_regions_cells.json").write_text(json.dumps(cells))
    output_dir = setup_fsspec_filesystem(str(tmp_path))

    regions = load_sampling_regions(output_dir, "cells")
    assert sampling_region_key_columns(regions) == ["in.nhgis_county_gisjoin", "in.nhgis_puma_gisjoin"]
    assert regions.filter(pl.col("in.nhgis_puma_gisjoin") == "G06000100")["in.sampling_region_id"].item() == 60801

    partition_dir = partition_catalogue_by_sampling_region(
        output_dir, catalogue_file_version="test", sampling_region_version="cells"
    )
    partitions = dict(iter_sampling_region_partitions(output_dir, partition_dir))
    assert set(partitions) == {"10601", "360501", "60801"}
    assert partitions["60801"]["in.nhgis_tract_gisjoin"].unique().to_list() == ["G0600010000100"]


def test_a_catalogue_cell_missing_from_a_cell_keyed_version_is_rejected(tmp_path):
    write_catalogue_files(tmp_path)
    (tmp_path / "sampling_regions_cells.json").write_text(json.dumps({"G0100010|G01000100": 10601}))
    output_dir = setup_fsspec_filesystem(str(tmp_path))

    with pytest.raises(ValueError, match="missing sampling regions"):
        partition_catalogue_by_sampling_region(
            output_dir, catalogue_file_version="test", sampling_region_version="cells"
        )


def test_staged_catalogue_partitions_are_reused_rather_than_rebuilt(tmp_path):
    write_catalogue_files(tmp_path)
    output_dir = setup_fsspec_filesystem(str(tmp_path))
    kwargs = {"catalogue_file_version": "test", "sampling_region_version": "test"}

    partition_dir = partition_catalogue_by_sampling_region(output_dir, **kwargs)

    # A rerun after a later failure must not repeat the pass over the whole catalogue
    (marker := tmp_path / "marker.txt").write_text("kept")
    partition_catalogue_by_sampling_region(output_dir, **kwargs)
    assert marker.exists()

    # Removing the catalogue leaves the staged partitions readable, proving they were reused
    (tmp_path / "pums_2019_5yrs_acs_catalogue_test.parquet").unlink()
    reused = partition_catalogue_by_sampling_region(output_dir, **kwargs)
    assert reused == partition_dir
    assert len(dict(iter_sampling_region_partitions(output_dir, reused))) == 3


def test_allocated_weights_cache_round_trips_by_sampling_region(tmp_path):
    output_dir = setup_fsspec_filesystem(str(tmp_path))
    allocated_df, _ = allocate_buildings_to_geography(
        make_geo_df(rows_per_cell=100), make_bs_df(), seed=7
    )
    allocated_df = allocated_df.with_columns(pl.lit(1).alias("weight"))

    write_allocated_weights(output_dir, allocated_df)
    reloaded = get_cached_allocated_weights(output_dir).collect()

    assert reloaded.height == allocated_df.height
    assert sorted(reloaded.columns) == sorted(allocated_df.columns)
    # The region is read back off the rows, not duplicated out of the directory name
    assert reloaded["in.sampling_region_id"].value_counts().sort("in.sampling_region_id").rows() == [
        (region, 100) for region in sorted(CELL_POOLS)
    ]


def test_reading_allocated_weights_before_they_are_written_says_so(tmp_path):
    with pytest.raises(FileNotFoundError, match="call create_allocated_weights"):
        get_cached_allocated_weights(setup_fsspec_filesystem(str(tmp_path)))


def test_coerce_vacant_join_keys_leaves_occupied_rows_alone():
    catalogue_df = pl.DataFrame(
        {
            "in.vacancy_status": ["Vacant", "Occupied"],
            "in.tenure": [None, "Owner"],
            "in.federal_poverty_level": [None, "400%+"],
            "in.heating_fuel": [None, "Natural Gas"],
        }
    )
    coerced = coerce_vacant_join_keys(catalogue_df)

    assert coerced["in.tenure"].to_list() == ["Not Available", "Owner"]
    assert coerced["in.federal_poverty_level"].to_list() == ["Not Available", "400%+"]
    assert coerced["in.heating_fuel"].to_list() == [None, "Natural Gas"]


# --- Allocated weights plus utility bills ------------------------------------------------------

def _bill_col(state: str | None, fuel: str, savings: bool = False) -> str:
    suffix = "_bill_savings..usd" if savings else "_bill..usd"
    prefix = f"{state}_" if state else ""
    return f"out.utility_bills.{prefix}{fuel}{suffix}"


def make_state_bills_sim_outs() -> pl.DataFrame:
    """Two buildings: 1 billed under AK and WA, 2 billed under WA only (its AK bills are null)."""
    return pl.DataFrame(
        {
            "bldg_id": [1, 2],
            "upgrade": [1, 1],
            "out.electricity.total.energy_consumption..kwh": [5000.0, 6000.0],
            _bill_col("ak", "electricity"): [1000.0, None],
            _bill_col("ak", "total"): [1500.0, None],
            _bill_col("ak", "electricity", savings=True): [100.0, None],
            _bill_col("ak", "total", savings=True): [150.0, None],
            _bill_col("wa", "electricity"): [500.0, 700.0],
            _bill_col("wa", "total"): [800.0, 900.0],
            _bill_col("wa", "electricity", savings=True): [50.0, 70.0],
            _bill_col("wa", "total", savings=True): [80.0, 90.0],
        }
    )


def make_state_allocation() -> pl.DataFrame:
    """Building 1 allocated to one AK and one WA housing unit, building 2 to two WA housing units."""
    return pl.DataFrame(
        {
            "bldg_id": [1, 1, 2, 2],
            "weight": [1, 1, 1, 1],
            "in.state": ["AK", "WA", "WA", "WA"],
            "in.nhgis_tract_gisjoin": ["G0200130000100", "G5300330001100", "G5300330001200", "G5300330001300"],
            "in.sampling_region_id": ["9", "9", "9", "9"],
            "in.tenure": "Owner",
        }
    )


def write_cached_sim_outs(tmp_path, sim_outs: pl.DataFrame, upgrade_id: int = 1) -> None:
    cache_dir = tmp_path / "cached_simulation_outputs" / f"upgrade={upgrade_id}"
    cache_dir.mkdir(parents=True)
    sim_outs.write_parquet(cache_dir / f"cached_simulation_outputs_upgrade{upgrade_id}.parquet")


def test_state_utility_bill_columns_group_by_state_and_drop_the_state_code():
    columns = make_state_bills_sim_outs().columns + ["out.utility_bills.total_bill..usd"]
    by_state = state_utility_bill_columns(columns)

    assert sorted(by_state) == ["AK", "WA"]
    assert by_state["AK"][_bill_col("ak", "total")] == _bill_col(None, "total")
    assert by_state["AK"][_bill_col("ak", "total", savings=True)] == _bill_col(None, "total", savings=True)
    # The single-scenario column, with no state code, is not a state's column
    assert not any(_bill_col(None, "total") in cols for cols in by_state.values())
    # Nothing but bill columns is picked up
    assert state_utility_bill_columns(["bldg_id", "out.electricity.total.energy_consumption..kwh"]) == {}


def test_states_with_different_bill_columns_are_rejected():
    columns = [_bill_col("ak", "total"), _bill_col("wa", "total"), _bill_col("wa", "propane")]
    with pytest.raises(ValueError, match="different sets of utility bill columns"):
        state_utility_bill_columns(columns)


def test_unpivot_gives_one_row_per_building_and_billed_state():
    bills = unpivot_state_utility_bills(make_state_bills_sim_outs().lazy()).collect()

    assert bills.sort(["bldg_id", "in.state"]).select(["bldg_id", "in.state"]).rows() == [
        (1, "AK"),
        (1, "WA"),
        (2, "WA"),
    ]
    assert bills.columns == ["bldg_id", "in.state"] + sorted(
        _bill_col(None, fuel, savings) for fuel in ("electricity", "total") for savings in (False, True)
    )
    ak = bills.filter((pl.col("bldg_id") == 1) & (pl.col("in.state") == "AK")).row(0, named=True)
    assert ak[_bill_col(None, "total")] == 1500.0
    assert ak[_bill_col(None, "electricity", savings=True)] == 100.0
    wa = bills.filter((pl.col("bldg_id") == 2) & (pl.col("in.state") == "WA")).row(0, named=True)
    assert wa[_bill_col(None, "total")] == 900.0


def test_unpivot_returns_none_without_state_bill_columns():
    sim_outs = make_state_bills_sim_outs().select(["bldg_id", "upgrade"]).lazy()
    assert unpivot_state_utility_bills(sim_outs) is None


def test_allocated_weights_plus_bills_carry_the_allocated_states_bills(tmp_path):
    output_dir = setup_fsspec_filesystem(str(tmp_path))
    write_cached_sim_outs(tmp_path, make_state_bills_sim_outs())
    write_allocated_weights(output_dir, make_state_allocation())

    create_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1)
    plus_bills = get_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1).collect()

    # One row per housing unit, the allocation columns intact, the bills and the hive keys added
    assert plus_bills.height == 4
    bill_cols = sorted(c for c in plus_bills.columns if c.startswith("out.utility_bills."))
    assert bill_cols == sorted(
        _bill_col(None, fuel, savings) for fuel in ("electricity", "total") for savings in (False, True)
    )
    assert set(plus_bills.columns) == set(make_state_allocation().columns) | set(bill_cols) | {"state", "upgrade"}
    assert plus_bills["upgrade"].unique().to_list() == [1]
    assert plus_bills.filter(pl.col("state") != pl.col("in.state")).height == 0
    # The energy column was not dragged along
    assert "out.electricity.total.energy_consumption..kwh" not in plus_bills.columns

    # Each housing unit has the bills of the state it was allocated to
    by_unit = plus_bills.sort("in.nhgis_tract_gisjoin").select(
        ["bldg_id", "in.state", _bill_col(None, "total"), _bill_col(None, "total", savings=True)]
    ).rows()
    assert by_unit == [
        (1, "AK", 1500.0, 150.0),
        (1, "WA", 800.0, 80.0),
        (2, "WA", 900.0, 90.0),
        (2, "WA", 900.0, 90.0),
    ]

    # Partitioned by state, one file per state and sampling region, named after all three
    state_files = sorted(p.relative_to(tmp_path).as_posix() for p in tmp_path.rglob("*plus_bills*.parquet"))
    assert state_files == [
        "cached_allocated_weights_plus_bills/upgrade=1/state=AK/cached_allocated_weights_plus_bills_upgrade1_AK_region9.parquet",
        "cached_allocated_weights_plus_bills/upgrade=1/state=WA/cached_allocated_weights_plus_bills_upgrade1_WA_region9.parquet",
    ]


def test_a_region_joined_in_slices_matches_one_joined_whole(tmp_path):
    cached = {}
    for rows_per_slice in (1_000, 1):
        path = tmp_path / f"slice{rows_per_slice}"
        path.mkdir()
        output_dir = setup_fsspec_filesystem(str(path))
        write_cached_sim_outs(path, make_state_bills_sim_outs())
        write_allocated_weights(output_dir, make_state_allocation())

        create_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1, rows_per_slice=rows_per_slice)
        cached[rows_per_slice] = (
            get_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1)
            .collect()
            .sort("in.nhgis_tract_gisjoin")
        )

    # One row per slice: the first slice keeps the unsliced name, the rest are numbered
    wa_dir = tmp_path / "slice1/cached_allocated_weights_plus_bills/upgrade=1/state=WA"
    wa_files = sorted(p.name for p in wa_dir.iterdir())
    assert wa_files == [
        f"cached_allocated_weights_plus_bills_upgrade1_WA_region9{suffix}.parquet"
        for suffix in ("_slice1", "_slice2", "_slice3")
    ]
    assert cached[1].equals(cached[1_000].select(cached[1].columns))


def split_every_partition_row_by_row(monkeypatch) -> None:
    """Make pl.PartitionBy start a new file for every row, as it does for a partition over 4 GiB."""

    partition_by = pl.PartitionBy

    def one_row_per_file(*args, **kwargs):
        return partition_by(*args, max_rows_per_file=1, approximate_bytes_per_file=None, **kwargs)

    monkeypatch.setattr(pl, "PartitionBy", one_row_per_file)


def test_a_state_written_as_several_files_keeps_every_housing_unit(tmp_path, monkeypatch):
    # The 8_15 run lost CA, NY, FL and TX: their partitions passed 4 GiB, and every file of a
    # state was given the same name, so each overwrote the one before it
    split_every_partition_row_by_row(monkeypatch)
    output_dir = setup_fsspec_filesystem(str(tmp_path))
    write_cached_sim_outs(tmp_path, make_state_bills_sim_outs())
    write_allocated_weights(output_dir, make_state_allocation())

    create_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1)
    plus_bills = get_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1).collect()

    assert plus_bills.height == 4
    assert sorted(plus_bills["in.nhgis_tract_gisjoin"].to_list()) == sorted(
        make_state_allocation()["in.nhgis_tract_gisjoin"].to_list()
    )
    wa_files = sorted(p.name for p in (tmp_path / "cached_allocated_weights_plus_bills/upgrade=1/state=WA").iterdir())
    assert wa_files == [
        "cached_allocated_weights_plus_bills_upgrade1_WA_region9.parquet",
        "cached_allocated_weights_plus_bills_upgrade1_WA_region9_1.parquet",
        "cached_allocated_weights_plus_bills_upgrade1_WA_region9_2.parquet",
    ]


def test_rewriting_the_bills_cache_drops_files_from_the_previous_write(tmp_path, monkeypatch):
    output_dir = setup_fsspec_filesystem(str(tmp_path))
    write_cached_sim_outs(tmp_path, make_state_bills_sim_outs())
    write_allocated_weights(output_dir, make_state_allocation())

    with monkeypatch.context() as m:
        split_every_partition_row_by_row(m)
        create_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1)
    # Written whole this time, so the WA_1 and WA_2 files of the first write must not survive
    create_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1)

    assert get_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1).collect().height == 4
    assert len(list(tmp_path.rglob("*plus_bills*.parquet"))) == 2


def test_a_partitioned_write_short_of_rows_raises(tmp_path):
    output_dir = setup_fsspec_filesystem(str(tmp_path))
    (tmp_path / "part=a").mkdir()
    pl.DataFrame({"x": [1, 2]}).write_parquet(tmp_path / "part=a" / "part_a.parquet")

    check_partitioned_row_count(output_dir, f"{tmp_path.as_posix()}/*/*.parquet", 2, "test")
    with pytest.raises(ValueError, match="hold 2 rows, but 3 were written"):
        check_partitioned_row_count(output_dir, f"{tmp_path.as_posix()}/*/*.parquet", 3, "test")


def test_a_housing_unit_allocated_to_a_state_its_building_was_not_billed_under_raises(tmp_path):
    output_dir = setup_fsspec_filesystem(str(tmp_path))
    write_cached_sim_outs(tmp_path, make_state_bills_sim_outs())
    # Building 2 has no AK bills, but one of its housing units is sent to Alaska
    allocation = make_state_allocation().with_columns(
        pl.when(pl.col("in.nhgis_tract_gisjoin") == "G5300330001300")
        .then(pl.lit("AK"))
        .otherwise(pl.col("in.state"))
        .alias("in.state")
    )
    write_allocated_weights(output_dir, allocation)

    with pytest.raises(ValueError, match=r"1 building/state pairs .* have no utility bills .*\(2, 'AK'\)"):
        create_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1)
    assert not (tmp_path / "cached_allocated_weights_plus_bills").exists()


def test_a_run_without_state_bills_is_cached_without_them(tmp_path, caplog):
    output_dir = setup_fsspec_filesystem(str(tmp_path))
    write_cached_sim_outs(tmp_path, make_state_bills_sim_outs().select(["bldg_id", "upgrade"]))
    write_allocated_weights(output_dir, make_state_allocation())

    with caplog.at_level("WARNING"):
        create_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1)
    assert "no per-state utility bill columns" in caplog.text

    plus_bills = get_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1).collect()
    assert plus_bills.height == 4
    assert not any(c.startswith("out.utility_bills.") for c in plus_bills.columns)
    assert set(plus_bills.columns) == set(make_state_allocation().columns) | {"state", "upgrade"}


def make_unmatched_rows(states: list[str], region_id: str = "9") -> pl.DataFrame:
    """Catalogue rows the fallback ladder could not fill: no building, so nothing to bill."""
    return pl.DataFrame(
        {
            "bldg_id": [None] * len(states),
            "weight": [1] * len(states),
            "in.state": states,
            "in.nhgis_tract_gisjoin": [f"G0200130000{200 + i}" for i in range(len(states))],
            "in.sampling_region_id": [region_id] * len(states),
            "in.tenure": "Owner",
        }
    ).cast({"bldg_id": pl.Int64})


def test_unmatched_housing_units_are_left_out_of_the_bills_cache(tmp_path, caplog):
    output_dir = setup_fsspec_filesystem(str(tmp_path))
    write_cached_sim_outs(tmp_path, make_state_bills_sim_outs())
    write_allocated_weights(output_dir, pl.concat([make_state_allocation(), make_unmatched_rows(["AK"])]))

    with caplog.at_level("INFO"):
        create_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1)
    plus_bills = get_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1).collect()

    assert "Leaving 1 of 5 allocated rows with no building" in caplog.text
    assert plus_bills.height == 4
    assert plus_bills["bldg_id"].null_count() == 0
    assert plus_bills[_bill_col(None, "total")].null_count() == 0


def test_a_region_with_no_matched_housing_units_writes_no_files(tmp_path):
    output_dir = setup_fsspec_filesystem(str(tmp_path))
    write_cached_sim_outs(tmp_path, make_state_bills_sim_outs())
    # Region 8 is wholly unmatched, and in a state no building was billed under
    write_allocated_weights(
        output_dir, pl.concat([make_state_allocation(), make_unmatched_rows(["OR", "OR"], region_id="8")])
    )

    create_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1)

    assert get_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1).collect().height == 4
    state_dirs = sorted(p.name for p in (tmp_path / "cached_allocated_weights_plus_bills/upgrade=1").iterdir())
    assert state_dirs == ["state=AK", "state=WA"]
    assert not any("region8" in p.name for p in tmp_path.rglob("*plus_bills*.parquet"))


def test_a_slice_with_no_matched_housing_units_writes_no_files(tmp_path):
    output_dir = setup_fsspec_filesystem(str(tmp_path))
    write_cached_sim_outs(tmp_path, make_state_bills_sim_outs())
    # Region 9's unmatched rows sit between its matched ones, so with one row per slice, slices
    # 1 and 2 hold no building, and the slices either side of them do
    allocation = make_state_allocation()
    write_allocated_weights(
        output_dir, pl.concat([allocation.head(1), make_unmatched_rows(["WA", "WA"]), allocation.tail(3)])
    )

    create_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1, rows_per_slice=1)
    plus_bills = get_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1).collect()

    assert sorted(plus_bills["in.nhgis_tract_gisjoin"].to_list()) == sorted(allocation["in.nhgis_tract_gisjoin"].to_list())
    files = sorted(p.name for p in tmp_path.rglob("*plus_bills*.parquet"))
    assert files == [
        "cached_allocated_weights_plus_bills_upgrade1_AK_region9.parquet",
        "cached_allocated_weights_plus_bills_upgrade1_WA_region9_slice3.parquet",
        "cached_allocated_weights_plus_bills_upgrade1_WA_region9_slice4.parquet",
        "cached_allocated_weights_plus_bills_upgrade1_WA_region9_slice5.parquet",
    ]


def test_an_allocation_with_no_matched_housing_units_raises(tmp_path):
    output_dir = setup_fsspec_filesystem(str(tmp_path))
    write_cached_sim_outs(tmp_path, make_state_bills_sim_outs())
    write_allocated_weights(output_dir, make_unmatched_rows(["AK", "WA"]))

    with pytest.raises(ValueError, match="None of the 2 allocated rows has a building"):
        create_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1)
    assert not (tmp_path / "cached_allocated_weights_plus_bills").exists()


def _emissions_col(region: str | None, fuel: str = "electricity", reduction: bool = False) -> str:
    kind = "emissions_reduction" if reduction else "emissions"
    suffix = f"_{region}" if region else ""
    return f"out.{kind}.{fuel}.lrmer_mid_case_25{suffix}..co2e_kg"


# The generic emissions columns each GEA region's columns are renamed to
GENERIC_EMISSIONS_COLS = sorted(
    [_emissions_col(None), _emissions_col(None, "total"), _emissions_col(None, reduction=True)]
)


def make_region_emissions_sim_outs() -> pl.DataFrame:
    """Building 1 run under MISO Central and PJM West, 2 under PJM West only, 3 under neither (AK).

    As in real outputs, the total emissions are filled in for every region, carrying only the
    fossil fuel emissions for the regions a building was not run under.
    """
    by_region = {
        "miso_central": [3000.0, None, None],
        "pjm_west": [3500.0, 4000.0, None],
    }
    fossil_fuels = [100.0, 100.0, 100.0]
    cols = {}
    for region, values in by_region.items():
        cols[_emissions_col(region)] = values
        cols[_emissions_col(region, "total")] = [(v or 0.0) + ff for v, ff in zip(values, fossil_fuels)]
        cols[_emissions_col(region, reduction=True)] = [v / 10 if v is not None else None for v in values]
    return pl.DataFrame(
        {
            "bldg_id": [1, 2, 3],
            "upgrade": [1, 1, 1],
            # Not tied to a region, so left alone
            "out.emissions.natural_gas.total..co2e_kg": [50.0, 60.0, 70.0],
            "out.emissions.total.fossil_fuels..co2e_kg": [50.0, 60.0, 70.0],
            **cols,
        }
    )


def make_county_allocation() -> pl.DataFrame:
    """Building 1 in an IL MISO Central and an IL PJM West county, 2 twice in PJM West, 3 in AK."""
    return pl.DataFrame(
        {
            "bldg_id": [1, 1, 2, 2, 3],
            "weight": [1, 1, 1, 1, 1],
            "in.state": ["IL", "IL", "IL", "IL", "AK"],
            "in.nhgis_county_gisjoin": ["G1700010", "G1700070", "G1700070", "G1700150", "G0200130"],
            "in.nhgis_tract_gisjoin": [
                "G1700010000100",
                "G1700070000100",
                "G1700070000200",
                "G1700150000100",
                "G0200130000100",
            ],
            "in.sampling_region_id": ["9", "9", "9", "9", "8"],
        }
    )


def test_gea_region_emissions_columns_group_by_region_and_drop_the_region():
    by_region = gea_region_emissions_columns(make_region_emissions_sim_outs().columns)

    assert sorted(by_region) == ["MISO Central", "PJM West"]
    assert by_region["MISO Central"][_emissions_col("miso_central")] == _emissions_col(None)
    assert by_region["PJM West"][_emissions_col("pjm_west", reduction=True)] == _emissions_col(None, reduction=True)
    assert all(sorted(cols.values()) == GENERIC_EMISSIONS_COLS for cols in by_region.values())
    # Emissions not tied to a region are not picked up
    assert gea_region_emissions_columns(["out.emissions.total.fossil_fuels..co2e_kg", _emissions_col(None)]) == {}


def test_regions_with_different_emissions_columns_are_rejected():
    columns = [_emissions_col("pjm_west"), _emissions_col("pjm_east"), _emissions_col("pjm_east", "total")]
    with pytest.raises(ValueError, match="different sets of emissions columns"):
        gea_region_emissions_columns(columns)


def test_county_gea_regions_match_the_housing_characteristic():
    """The county lookup must place every county where the simulation's TSV does."""
    project_dir = Path(__file__).resolve().parents[3] / "project_national" / "housing_characteristics"
    tsv = pl.read_csv(
        project_dir / "Generation And Emissions Assessment Region.tsv", separator="\t", infer_schema_length=0
    )
    options = [col for col in tsv.columns if col.startswith("Option=")]
    tsv_regions = (
        tsv.unpivot(index="Dependency=County", on=options)
        .filter(pl.col("value").cast(pl.Float64) > 0)
        .select(
            pl.col("Dependency=County").alias("in.resstock_county_id"),
            pl.col("variable").str.strip_prefix("Option=").alias("tsv_region"),
        )
    )
    # Each county takes a single region
    assert tsv_regions["in.resstock_county_id"].is_unique().all()

    county_names = pl.read_csv(
        Path(__file__).resolve().parents[1] / "resources" / "gisdata" / "spatial_tract_lookup_table_publish_v12.csv",
        columns=["in.nhgis_county_gisjoin", "in.resstock_county_id"],
    ).unique()
    compared = (
        load_county_gea_regions()
        .join(county_names, on="in.nhgis_county_gisjoin", how="inner")
        .join(tsv_regions, on="in.resstock_county_id", how="inner")
    )
    assert compared.height >= 3100
    assert compared.filter(pl.col(GEA_REGION_COL) != pl.col("tsv_region")).height == 0
    assert load_county_gea_regions()["in.nhgis_county_gisjoin"].is_unique().all()


def test_renamed_counties_take_the_region_of_the_code_the_lookup_knows():
    regions = dict(load_county_gea_regions().rows())
    # Shannon County, SD under its Oglala Lakota code; Kusilvak, AK under its Wade Hampton code
    assert regions["G4601130"] == regions["G4601020"] == "SPP North"
    assert regions["G0201580"] == regions["G0202700"] == "None"


def test_unpivot_gives_one_row_per_building_and_region_it_was_run_under():
    emissions = unpivot_gea_region_emissions(make_region_emissions_sim_outs().lazy()).collect()

    assert emissions.columns == ["bldg_id", GEA_REGION_COL] + GENERIC_EMISSIONS_COLS
    assert emissions.sort(["bldg_id", GEA_REGION_COL]).select(["bldg_id", GEA_REGION_COL]).rows() == [
        (1, "MISO Central"),
        (1, "PJM West"),
        (2, "PJM West"),
    ]


def test_allocated_weights_carry_the_allocated_regions_emissions(tmp_path):
    output_dir = setup_fsspec_filesystem(str(tmp_path))
    write_cached_sim_outs(tmp_path, make_region_emissions_sim_outs())
    write_allocated_weights(output_dir, make_county_allocation())

    create_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1)
    plus = get_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1).collect()

    assert plus.height == 5
    assert set(plus.columns) == (
        set(make_county_allocation().columns) | set(GENERIC_EMISSIONS_COLS) | {GEA_REGION_COL, "state", "upgrade"}
    )
    by_unit = plus.sort("in.nhgis_tract_gisjoin").select(
        ["bldg_id", GEA_REGION_COL, _emissions_col(None), _emissions_col(None, "total")]
    ).rows()
    assert by_unit == [
        (3, "None", None, None),
        (1, "MISO Central", 3000.0, 3100.0),
        (1, "PJM West", 3500.0, 3600.0),
        (2, "PJM West", 4000.0, 4100.0),
        (2, "PJM West", 4000.0, 4100.0),
    ]


def test_a_housing_unit_allocated_to_a_region_its_building_was_not_run_under_raises(tmp_path):
    output_dir = setup_fsspec_filesystem(str(tmp_path))
    write_cached_sim_outs(tmp_path, make_region_emissions_sim_outs())
    # Building 2 has no MISO Central emissions, but one of its housing units is sent there
    allocation = make_county_allocation().with_columns(
        pl.when(pl.col("in.nhgis_tract_gisjoin") == "G1700150000100")
        .then(pl.lit("G1700010"))
        .otherwise(pl.col("in.nhgis_county_gisjoin"))
        .alias("in.nhgis_county_gisjoin")
    )
    write_allocated_weights(output_dir, allocation)

    with pytest.raises(ValueError, match=r"1 building/GEA region pairs .* no emissions .*\(2, 'MISO Central'\)"):
        create_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1)


def test_an_allocated_county_with_no_gea_region_raises(tmp_path):
    output_dir = setup_fsspec_filesystem(str(tmp_path))
    write_cached_sim_outs(tmp_path, make_region_emissions_sim_outs())
    allocation = make_county_allocation().with_columns(
        pl.when(pl.col("bldg_id") == 3).then(pl.lit("G9900000")).otherwise(pl.col("in.nhgis_county_gisjoin"))
        .alias("in.nhgis_county_gisjoin")
    )
    write_allocated_weights(output_dir, allocation)

    with pytest.raises(ValueError, match=r"1 counties .* no GEA region .*G9900000"):
        create_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1)
