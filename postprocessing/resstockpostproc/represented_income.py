"""The income of the households each published row represents.

A simulated building's income characteristics (Income, Federal Poverty Level, Area Median Income
and the TSVs that depend on them) were sampled where the building was simulated. Allocation
then spreads the building over catalogue housing units across its sampling region, matching
federal poverty level but not income, PUMA or county, so those characteristics describe the
simulated household rather than the households the building stands in for.

Every catalogue housing unit is paired with a real PUMS household (household_id), whose income
and size are published as a truth file beside the catalogue. This module joins them onto the
allocated weights and bins each housing unit's income the way the housing characteristics do:

    in.income, in.income_recs_2015, in.income_recs_2020 : from the household's income
    in.area_median_income : from its income and size against the HUD FY2019 income limits of
                            the county the housing unit is in
    in.federal_poverty_level : the catalogue's, which allocation keys on and which the
                               household's income and size reproduce

The export then groups each building's housing units by these bins as well as by geography, so
every published row describes households that share them, and averages the households' incomes
into in.representative_income. The building's own sampled values are published as
in.as_simulated_*.
"""

import logging
from itertools import pairwise

import polars as pl

logger = logging.getLogger(__name__)

# Truth files published beside the catalogue in the truth-data bucket. Built in
# resstock-estimation by sources/pums/pums2019_5yrs/household_income_lookup.py and
# hud_county_income_limits.py.
HOUSEHOLD_INCOME_FILE = "pums_2019_5yrs_household_income_v1.parquet"
COUNTY_INCOME_LIMITS_FILE = "fy2019_hud_income_limits_by_county_v1.parquet"
TRUTH_DATA_PREFIX = "truth_data/v01/StockE"

# Each housing unit's household income in 2019 dollars, unweighted. Null for vacant units.
# Averaged into in.representative_income by the export, then dropped.
HOUSEHOLD_INCOME_COL = "household_income"
REPRESENTATIVE_INCOME_COL = "in.representative_income"

NOT_AVAILABLE = "Not Available"

# The bins the Income, Income RECS2015 and Income RECS2020 housing characteristics use:
# (upper edge exclusive, label), then the label of the open top bin
_INCOME_EDGES = [10000, 15000, 20000, 25000, 30000, 35000, 40000, 45000, 50000, 60000, 70000, 80000, 100000,
                 120000, 140000, 160000, 180000, 200000]
INCOME_BINS = (
    [(10000, "<10000")] + [(hi, f"{lo}-{hi - 1}") for lo, hi in pairwise(_INCOME_EDGES)],
    "200000+",
)
INCOME_RECS_2015_BINS = (
    [(20000, "<20000"), (40000, "20000-39999"), (60000, "40000-59999"), (80000, "60000-79999"),
     (100000, "80000-99999"), (120000, "100000-119999"), (140000, "120000-139999")],
    "140000+",
)
INCOME_RECS_2020_BINS = (
    [(20000, "<20000"), (40000, "20000-39999"), (60000, "40000-59999"), (100000, "60000-99999"),
     (150000, "100000-149999")],
    "150000+",
)

# Area Median Income bin edges [%] and labels, as resstock-estimation's
# load_area_median_income_bins. The county income limits file has an ami_<edge> column for each.
AMI_BIN_EDGES = [30, 60, 80, 100, 120, 150]
AMI_BINS = (
    [(edge, label) for edge, label in zip(AMI_BIN_EDGES, ["0-30%", "30-60%", "60-80%", "80-100%", "100-120%",
                                                         "120-150%"])],
    "150%+",
)
# HUD tabulates income limits for households of up to this many persons
AMI_MAX_OCCUPANTS = 8

# The represented income columns, which the export groups each building's housing units by.
# in.federal_poverty_level comes with the catalogue; the others are added here.
REPRESENTED_INCOME_COLS = [
    "in.income",
    "in.income_recs_2015",
    "in.income_recs_2020",
    "in.federal_poverty_level",
    "in.area_median_income",
]

# The simulated building's own values, published under these names. Caches written before the
# column definitions named them in.as_simulated_* carry the old names, renamed on export.
AS_SIMULATED_RENAMES = {col: col.replace("in.", "in.as_simulated_", 1) for col in REPRESENTED_INCOME_COLS}


def _bin(value: pl.Expr, bins: tuple[list[tuple[float, str]], str]) -> pl.Expr:
    """Label each value with the bin it falls in, or Not Available where it is null."""
    edges, top_label = bins
    expr = pl.lit(top_label)
    for edge, label in reversed(edges):
        expr = pl.when(value < edge).then(pl.lit(label)).otherwise(expr)
    return pl.when(value.is_null()).then(pl.lit(NOT_AVAILABLE)).otherwise(expr)


def _household_size_adjustment(occupants: pl.Expr) -> pl.Expr:
    """HUD's household size adjustment to the four-person income limit: 10% less for each
    person fewer than four, 8% more for each person more."""
    occupants = occupants.cast(pl.Float64)
    fewer = pl.min_horizontal(occupants - 4, pl.lit(0.0))
    more = pl.max_horizontal(occupants - 4, pl.lit(0.0))
    return 1 + fewer * 0.1 + more * 0.08


def area_median_income(income: pl.Expr, occupants: pl.Expr) -> pl.Expr:
    """Bin income against the ami_<edge> income limits joined onto each row.

    Households larger than HUD tabulates use its largest household's limits scaled by the
    household size adjustment, rounded to the nearest $50, as resstock-estimation does.
    """
    extrapolation = (
        pl.when(occupants > AMI_MAX_OCCUPANTS)
        .then(_household_size_adjustment(occupants) / _household_size_adjustment(pl.lit(AMI_MAX_OCCUPANTS)))
        .otherwise(1.0)
    )
    edges, top_label = AMI_BINS
    expr = pl.lit(top_label)
    for edge, label in reversed(edges):
        limit = (pl.col(f"ami_{edge}") * extrapolation / 50).round(0) * 50
        expr = pl.when(income < limit).then(pl.lit(label)).otherwise(expr)
    # Without its county's limits every comparison is null and would fall through to the top
    # bin, so a household missing them is Not Available, which the coverage check rejects
    no_limits = pl.any_horizontal([pl.col(f"ami_{edge}").is_null() for edge in AMI_BIN_EDGES])
    return pl.when(income.is_null() | no_limits).then(pl.lit(NOT_AVAILABLE)).otherwise(expr)


def check_household_income(household_income: pl.DataFrame) -> pl.DataFrame:
    """Check the household income truth file's shape and return its columns, renamed for the join."""
    required = {"household_id", "income_2019", "occupants"}
    missing = required - set(household_income.columns)
    if missing:
        raise ValueError(f"Household income file is missing columns: {sorted(missing)}")
    if household_income["household_id"].n_unique() != household_income.height:
        raise ValueError("household_id is not unique in the household income file")
    return household_income.select(
        "household_id",
        pl.col("income_2019").cast(pl.Float64).alias(HOUSEHOLD_INCOME_COL),
        pl.col("occupants").cast(pl.Int16).alias("household_occupants"),
    )


def check_county_income_limits(income_limits: pl.DataFrame) -> pl.DataFrame:
    """Check the county income limits truth file's shape and return the columns the binning uses."""
    limit_cols = [f"ami_{edge}" for edge in AMI_BIN_EDGES]
    missing = ({"county_gisjoin", "occupants"} | set(limit_cols)) - set(income_limits.columns)
    if missing:
        raise ValueError(f"County income limits file is missing columns: {sorted(missing)}")
    if income_limits.select("county_gisjoin", "occupants").is_duplicated().any():
        raise ValueError("County income limits file has more than one row per county and household size")
    return income_limits.select(
        pl.col("county_gisjoin").alias("in.nhgis_county_gisjoin"),
        pl.col("occupants").cast(pl.Int16).alias("_ami_occupants"),
        *[pl.col(col).cast(pl.Float64) for col in limit_cols],
    )


def add_represented_income(
    alloc_wts: pl.LazyFrame, household_income: pl.DataFrame, county_income_limits: pl.DataFrame
) -> pl.LazyFrame:
    """Add each housing unit's household income and its represented income bins.

    Args:
        alloc_wts: Allocated weights, one row per housing unit, with household_id,
            in.nhgis_county_gisjoin and in.federal_poverty_level
        household_income: The output of check_household_income
        county_income_limits: The output of check_county_income_limits

    Returns:
        alloc_wts with HOUSEHOLD_INCOME_COL and the REPRESENTED_INCOME_COLS other than
        in.federal_poverty_level added. Both joins are left joins on unique keys, so the row
        count is unchanged.
    """
    income = pl.col(HOUSEHOLD_INCOME_COL)
    occupants = pl.col("household_occupants")
    limit_cols = [f"ami_{edge}" for edge in AMI_BIN_EDGES]
    return (
        alloc_wts.join(household_income.lazy(), on="household_id", how="left")
        .with_columns(pl.min_horizontal(occupants, pl.lit(AMI_MAX_OCCUPANTS, dtype=pl.Int16)).alias("_ami_occupants"))
        .join(county_income_limits.lazy(), on=["in.nhgis_county_gisjoin", "_ami_occupants"], how="left")
        .with_columns(
            _bin(income, INCOME_BINS).alias("in.income"),
            _bin(income, INCOME_RECS_2015_BINS).alias("in.income_recs_2015"),
            _bin(income, INCOME_RECS_2020_BINS).alias("in.income_recs_2020"),
            area_median_income(income, occupants).alias("in.area_median_income"),
        )
        .drop(["household_occupants", "_ami_occupants"] + limit_cols)
    )


def check_represented_income_coverage(alloc_wts: pl.LazyFrame) -> None:
    """Every occupied housing unit must have found its household's income, and every one with
    an income its county's income limits.

    An occupied unit with an income that is binned Not Available for area median income can
    only have missed its county's income limits.

    Args:
        alloc_wts: The output of add_represented_income

    Raises:
        ValueError: If any occupied housing unit has no income, or an income but no area
            median income
    """
    occupied = pl.col("in.vacancy_status") == "Occupied"
    stats = (
        alloc_wts.select(
            (occupied & pl.col(HOUSEHOLD_INCOME_COL).is_null()).sum().alias("occupied_without_income"),
            (occupied & pl.col(HOUSEHOLD_INCOME_COL).is_not_null()
             & (pl.col("in.area_median_income") == NOT_AVAILABLE)).sum().alias("occupied_without_income_limits"),
            occupied.sum().alias("occupied"),
        )
        .collect(engine="streaming")
        .row(0, named=True)
    )
    logger.info(f"Represented income coverage: {stats}")
    if stats["occupied_without_income"] or stats["occupied_without_income_limits"]:
        raise ValueError(
            f"Occupied housing units without a household income or county income limits: {stats}. "
            f"Check that {HOUSEHOLD_INCOME_FILE} was built from the same catalogue as the allocation "
            f"and that {COUNTY_INCOME_LIMITS_FILE} covers every county in it."
        )


def rename_simulated_income_columns(sim_outs: pl.LazyFrame) -> pl.LazyFrame:
    """Rename a simulation outputs cache's income columns to their in.as_simulated_* names.

    Caches written with the current column definitions already carry those names; older ones
    carry the plain names, which would collide with the represented columns in the export's join.
    """
    names = set(sim_outs.collect_schema().names())
    renames = {old: new for old, new in AS_SIMULATED_RENAMES.items() if old in names and new not in names}
    if renames:
        logger.info(f"Renaming simulated income columns: {renames}")
        sim_outs = sim_outs.rename(renames)
    return sim_outs


def add_energy_burden(df: pl.LazyFrame) -> pl.LazyFrame:
    """Add the energy burden of the households each row represents, and its savings.

    Burden is the row's per-housing-unit utility bill, less the cost of electric vehicle charging
    (transportation is excluded, as in DOE's LEAD tool), as a percentage of the row's average
    household income. Both are averages over the same housing units, so this is the ratio of
    mean bill to mean income, which a few households with zero or negative income cannot blow up.
    It is null where that average income is null (vacant units) or not positive.

    The electric vehicle charging cost uses the simulated building's electricity marginal rate,
    which is its allocated state's rate as long as sampling regions do not cross states. With
    several bill scenarios that column is comma-separated and the first is used.

    Args:
        df: Export rows carrying REPRESENTATIVE_INCOME_COL, the total bill (and, for an upgrade,
            bill savings) columns, electric vehicle charging energy (and savings) and
            in.utility_bill_electricity_marginal_rates

    Returns:
        df with out.energy_burden..percentage, and out.energy_burden_savings..percentage when
        the bill savings column is present. A frame without the total bill column (no bills
        published) is returned unchanged.
    """
    names = set(df.collect_schema().names())
    if "out.utility_bills.total_bill..usd" not in names:
        return df

    income = pl.col(REPRESENTATIVE_INCOME_COL)
    rate = (
        pl.col("in.utility_bill_electricity_marginal_rates").cast(pl.String).str.split(",").list.first()
        .str.strip_chars().cast(pl.Float64)
    )

    def ev_cost(kwh_col: str) -> pl.Expr:
        return (rate * pl.col(kwh_col)).fill_null(0.0) if kwh_col in names else pl.lit(0.0)

    def burden(bill_col: str, kwh_col: str, name: str) -> pl.Expr:
        return (
            pl.when(income > 0)
            .then((pl.col(bill_col) - ev_cost(kwh_col)) / income * 100)
            .otherwise(None)
            .alias(name)
        )

    cols = [
        burden(
            "out.utility_bills.total_bill..usd",
            "out.electricity.ev_charging.energy_consumption..kwh",
            "out.energy_burden..percentage",
        )
    ]
    if "out.utility_bills.total_bill_savings..usd" in names:
        cols.append(
            burden(
                "out.utility_bills.total_bill_savings..usd",
                "out.electricity.ev_charging.energy_savings..kwh",
                "out.energy_burden_savings..percentage",
            )
        )
    return df.with_columns(cols)
