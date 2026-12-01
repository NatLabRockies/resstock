"""Tests for the income of the households each published row represents (represented_income)."""

import polars as pl
import pytest

from resstockpostproc.allocated_weights import (
    create_allocated_weights_plus_util_bills_for_upgrade,
    get_allocated_weights_plus_util_bills_for_upgrade,
    write_allocated_weights,
)
from resstockpostproc.metadata_and_annual_results import aggregate_allocated_weights_to_geography
from resstockpostproc.represented_income import (
    COUNTY_INCOME_LIMITS_FILE,
    HOUSEHOLD_INCOME_COL,
    HOUSEHOLD_INCOME_FILE,
    REPRESENTATIVE_INCOME_COL,
    add_energy_burden,
    add_represented_income,
    check_county_income_limits,
    check_household_income,
    check_represented_income_coverage,
    rename_simulated_income_columns,
)
from resstockpostproc.tests.test_allocated_weights import (
    make_state_allocation,
    make_state_bills_sim_outs,
    write_cached_sim_outs,
)
from resstockpostproc.utils import get_col_maps, setup_fsspec_filesystem

COUNTY = "G5300330"

# A county whose limits are round numbers: 4-person median income of $100,000, and limits for
# other household sizes from HUD's household size adjustment
FOUR_PERSON_MEDIAN = 100_000.0


def _adjustment(occupants: int) -> float:
    return 1 + min(occupants - 4, 0) * 0.1 + max(occupants - 4, 0) * 0.08


def make_county_income_limits() -> pl.DataFrame:
    return pl.DataFrame(
        [
            {
                "county_gisjoin": COUNTY,
                "occupants": occ,
                **{f"ami_{edge}": FOUR_PERSON_MEDIAN * _adjustment(occ) * edge / 100 for edge in [30, 60, 80, 100,
                                                                                                    120, 150]},
            }
            for occ in range(1, 9)
        ]
    )


def make_household_income() -> pl.DataFrame:
    return pl.DataFrame(
        {
            "household_id": ["h1", "h2", "h3", "h4", "hv"],
            "income_2019": [9_999.0, 145_000.0, 59_000.0, 200_000.0, None],
            "occupants": pl.Series([1, 4, 4, 10, None], dtype=pl.Int16),
        }
    )


def represented(alloc: pl.DataFrame) -> pl.DataFrame:
    return add_represented_income(
        alloc.lazy(),
        check_household_income(make_household_income()),
        check_county_income_limits(make_county_income_limits()),
    ).collect()


def make_alloc(household_ids: list[str]) -> pl.DataFrame:
    return pl.DataFrame(
        {
            "household_id": household_ids,
            "in.nhgis_county_gisjoin": COUNTY,
            "in.vacancy_status": ["Vacant" if h == "hv" else "Occupied" for h in household_ids],
        }
    )


def test_household_income_is_binned_as_the_housing_characteristics_bin_it():
    out = represented(make_alloc(["h1", "h2", "h3", "h4", "hv"]))

    assert out[HOUSEHOLD_INCOME_COL].to_list() == [9_999.0, 145_000.0, 59_000.0, 200_000.0, None]
    assert out["in.income"].to_list() == ["<10000", "140000-159999", "50000-59999", "200000+", "Not Available"]
    assert out["in.income_recs_2015"].to_list() == ["<20000", "140000+", "40000-59999", "140000+", "Not Available"]
    # RECS 2020's 150k edge falls inside the 140-160k income bin, so it is binned from the income
    assert out["in.income_recs_2020"].to_list() == [
        "<20000", "100000-149999", "40000-59999", "150000+", "Not Available"
    ]
    # The joins leave one row per housing unit and drop their helper columns
    assert out.height == 5
    assert not [c for c in out.columns if c.startswith(("ami_", "_ami", "household_occupants"))]


def test_area_median_income_uses_the_county_limits_for_the_household_size():
    out = represented(make_alloc(["h1", "h2", "h3", "h4", "hv"]))

    # h1: 1 person, limit at 30% is 100k * 0.7 * 0.3 = 21,000, so $9,999 is 0-30%
    # h2: 4 people, $145,000 against limits of $120,000 (120%) and $150,000 (150%)
    # h3: 4 people, $59,000 is just under the 60% limit of $60,000
    # h4: 10 people, beyond HUD's 8: the 8-person limits scaled by adjustment(10) / adjustment(8),
    #     so the 150% limit is 150,000 * 1.48 = $222,000 and $200,000 is 120-150%
    assert out["in.area_median_income"].to_list() == ["0-30%", "120-150%", "30-60%", "120-150%", "Not Available"]


def test_income_limits_are_rounded_to_the_nearest_50_dollars_as_resstock_estimation_rounds_them():
    limits = make_county_income_limits().with_columns(pl.col("ami_60") + 20.0)  # $60,020 for 4 people
    out = add_represented_income(
        pl.DataFrame({"household_id": ["h"], "in.nhgis_county_gisjoin": [COUNTY]}).lazy(),
        check_household_income(
            pl.DataFrame(
                {"household_id": ["h"], "income_2019": [60_010.0], "occupants": pl.Series([4], dtype=pl.Int16)}
            )
        ),
        check_county_income_limits(limits),
    ).collect()

    # $60,020 rounds to $60,000, so $60,010 is above the 60% limit
    assert out["in.area_median_income"].to_list() == ["60-80%"]


def test_coverage_check_rejects_an_occupied_unit_without_a_household():
    with pytest.raises(ValueError, match="without a household income"):
        check_represented_income_coverage(
            represented(make_alloc(["h1", "missing"])).lazy()
        )
    # A vacant unit has no income, and that is fine
    check_represented_income_coverage(represented(make_alloc(["h1", "hv"])).lazy())


def test_coverage_check_rejects_an_occupied_unit_in_a_county_without_limits():
    alloc = make_alloc(["h1"]).with_columns(pl.lit("G9999990").alias("in.nhgis_county_gisjoin"))
    with pytest.raises(ValueError, match="county income limits"):
        check_represented_income_coverage(represented(alloc).lazy())


def test_truth_file_checks_reject_duplicate_keys():
    with pytest.raises(ValueError, match="not unique"):
        check_household_income(pl.concat([make_household_income(), make_household_income()]))
    with pytest.raises(ValueError, match="more than one row"):
        check_county_income_limits(pl.concat([make_county_income_limits(), make_county_income_limits()]))


def test_simulated_income_columns_are_renamed_once():
    sim_outs = pl.DataFrame(
        {"bldg_id": [1], "in.income": ["<10000"], "in.federal_poverty_level": ["0-100%"], "in.occupants": ["1"]}
    ).lazy()
    renamed = rename_simulated_income_columns(sim_outs)

    assert renamed.collect_schema().names() == [
        "bldg_id", "in.as_simulated_income", "in.as_simulated_federal_poverty_level", "in.occupants"
    ]
    assert rename_simulated_income_columns(renamed).collect_schema().names() == renamed.collect_schema().names()


def test_every_published_income_column_is_defined():
    published = {m["published_name"] for m in get_col_maps() if "yes" in m["publish_in_full"]}
    for col in ["in.income", "in.income_recs_2015", "in.income_recs_2020", "in.federal_poverty_level",
                "in.area_median_income", REPRESENTATIVE_INCOME_COL, "out.energy_burden..percentage",
                "out.energy_burden_savings..percentage"]:
        assert col in published
        if col.startswith("in.") and col != REPRESENTATIVE_INCOME_COL:
            assert col.replace("in.", "in.as_simulated_", 1) in published


def test_energy_burden_excludes_ev_charging_and_is_null_without_positive_income():
    rows = pl.DataFrame(
        {
            REPRESENTATIVE_INCOME_COL: [50_000.0, 0.0, None, 20_000.0],
            "out.utility_bills.total_bill..usd": [2_000.0, 1_000.0, 1_000.0, 1_500.0],
            "out.utility_bills.total_bill_savings..usd": [200.0, 100.0, 100.0, 0.0],
            "out.electricity.ev_charging.energy_consumption..kwh": [0.0, 0.0, 0.0, 2_000.0],
            "out.electricity.ev_charging.energy_savings..kwh": [0.0, 0.0, 0.0, 1_000.0],
            "in.utility_bill_electricity_marginal_rates": ["0.1", "0.1", "0.1", "0.25, 0.3"],
        }
    )
    out = add_energy_burden(rows.lazy()).collect()

    # (1500 - 0.25 * 2000) / 20000 = 5%: the first of several bill scenarios' rates is used
    assert out["out.energy_burden..percentage"].to_list() == [4.0, None, None, 5.0]
    # (0 - 0.25 * 1000) / 20000: the EV's saved charging is not counted as a bill saving
    assert out["out.energy_burden_savings..percentage"].to_list() == [0.4, None, None, -1.25]


def test_energy_burden_is_skipped_without_bills():
    rows = pl.DataFrame({REPRESENTATIVE_INCOME_COL: [1.0]}).lazy()
    assert add_energy_burden(rows).collect_schema().names() == [REPRESENTATIVE_INCOME_COL]


def test_aggregation_splits_a_building_by_represented_income_and_averages_income():
    alloc = pl.DataFrame(
        {
            "upgrade": [0, 0, 0, 0],
            "bldg_id": [1, 1, 1, 1],
            "weight": [1, 1, 2, 1],
            "in.state": "WA",
            "in.income": ["50000-59999", "50000-59999", "200000+", "Not Available"],
            "in.income_recs_2015": ["40000-59999", "40000-59999", "140000+", "Not Available"],
            "in.income_recs_2020": ["40000-59999", "40000-59999", "150000+", "Not Available"],
            "in.federal_poverty_level": ["200-300%", "200-300%", "400%+", "Not Available"],
            "in.area_median_income": ["30-60%", "30-60%", "150%+", "Not Available"],
            HOUSEHOLD_INCOME_COL: [50_000.0, 59_000.0, 300_000.0, None],
        }
    ).lazy()
    agg = (
        aggregate_allocated_weights_to_geography(alloc, geographic_aggregation_levels=["in.state"])
        .collect()
        .sort("in.income")
    )

    assert agg.select("in.income", "weight", REPRESENTATIVE_INCOME_COL).rows() == [
        ("200000+", 2, 300_000.0),
        ("50000-59999", 2, 54_500.0),
        ("Not Available", 1, None),
    ]
    assert HOUSEHOLD_INCOME_COL not in agg.columns


def test_aggregation_without_represented_income_splits_by_geography_only():
    alloc = pl.DataFrame({"upgrade": [0, 0], "bldg_id": [1, 1], "weight": [1, 1], "in.state": "WA"}).lazy()
    agg = aggregate_allocated_weights_to_geography(alloc, geographic_aggregation_levels=["in.state"]).collect()

    assert agg.height == 1
    assert REPRESENTATIVE_INCOME_COL not in agg.columns


def test_allocated_weights_plus_bills_carry_represented_income(tmp_path):
    output_dir = setup_fsspec_filesystem(str(tmp_path))
    write_cached_sim_outs(tmp_path, make_state_bills_sim_outs())
    write_allocated_weights(
        output_dir,
        make_state_allocation().with_columns(
            pl.Series("household_id", ["h1", "h2", "h3", "hv"]),
            pl.Series("in.vacancy_status", ["Occupied", "Occupied", "Occupied", "Vacant"]),
            pl.lit(COUNTY).alias("in.nhgis_county_gisjoin"),
            pl.Series("in.federal_poverty_level", ["0-100%", "400%+", "300-400%", "Not Available"]),
        ),
    )
    # Pre-staged truth files are used rather than downloaded
    make_household_income().write_parquet(tmp_path / HOUSEHOLD_INCOME_FILE)
    make_county_income_limits().write_parquet(tmp_path / COUNTY_INCOME_LIMITS_FILE)

    create_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1)
    plus_bills = get_allocated_weights_plus_util_bills_for_upgrade(output_dir, upgrade_id=1).collect()

    assert plus_bills.height == 4
    by_household = {row["household_id"]: row for row in plus_bills.iter_rows(named=True)}
    assert by_household["h2"]["in.income"] == "140000-159999"
    assert by_household["h2"][HOUSEHOLD_INCOME_COL] == 145_000.0
    assert by_household["h3"]["in.area_median_income"] == "30-60%"
    assert by_household["hv"]["in.income"] == "Not Available"
    # The bills are still joined on as before
    assert by_household["h1"]["out.utility_bills.total_bill..usd"] == 1500.0
