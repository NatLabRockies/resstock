"""
Script to write buildstockbatch's annual results parquet out as CSVs for CI.

Usage: python parquet_results_to_csv.py [--publication] <results_dir> [<results_dir> ...]

Example: python parquet_results_to_csv.py project_national/national_baseline project_testing/testing_baseline
         python parquet_results_to_csv.py --publication project_national/sdr_upgrades_amy2018

buildstockbatch no longer writes results_csvs/results_upXX.csv.gz (NatLabRockies/buildstockbatch#539):
the CSVs held the same rows as the parquet and were the slowest part of annual postprocessing at
production scale. The CI steps and test scripts still read results_csvs/results_upXX.csv, so this
writes them from parquet/baseline/results_up00.parquet and
parquet/upgrades/upgrade=X/results_upXX.parquet. The parquet is the frame the CSV was written from,
with building_id moved from the index to the first column, so writing it without an index gives
the old layout.

With --publication it reads the published results instead: publish_annual_results writes one row
per building, with the published column names, to
publication/cached_simulation_outputs/upgrade=X/cached_simulation_outputs_upgradeX.parquet. These
replace the results_csvs_pub CSVs buildstockbatch wrote before the resstockpostproc publication
pipeline, and are written to publication/results_csvs/results_upXX.csv.

The CSVs are written uncompressed, as the old gunzip steps left them.
"""

import pathlib
import re
import sys

import pandas as pd

args = sys.argv[1:]
publication = "--publication" in args
results_dirs = [pathlib.Path(a) for a in args if a != "--publication"]
if not results_dirs:
    sys.exit(__doc__)

for results_dir in results_dirs:
    if publication:
        source_dir = results_dir / "publication" / "cached_simulation_outputs"
        sources = sorted(source_dir.glob("upgrade=*/cached_simulation_outputs_upgrade*.parquet"))
        csv_dir = results_dir / "publication" / "results_csvs"
    else:
        source_dir = results_dir / "parquet"
        sources = sorted(source_dir.glob("baseline/results_up*.parquet")) + sorted(
            source_dir.glob("upgrades/upgrade=*/results_up*.parquet")
        )
        csv_dir = results_dir / "results_csvs"
    if not sources:
        sys.exit(f"ERROR: No annual results parquet under {source_dir}")

    csv_dir.mkdir(exist_ok=True)
    for parquet_file in sources:
        upgrade_id = int(re.search(r"(\d+)$", parquet_file.stem).group(1))
        csv_file = csv_dir / f"results_up{upgrade_id:02d}.csv"
        df = pd.read_parquet(parquet_file)
        df.to_csv(csv_file, index=False, lineterminator="\n")
        print(f"Wrote {csv_file} ({len(df)} rows) from {parquet_file}")
