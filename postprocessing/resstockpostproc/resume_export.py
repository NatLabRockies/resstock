#!/usr/bin/env python3
"""
Resume the final export step of process_bsb_results.py for a range of upgrades.

Use this when a process_bsb_results.py run got through every caching step
(simulation outputs, allocated weights, allocated weights plus bills) but died
during the export. It runs only export_metadata_and_annual_results_for_upgrade,
reading the caches already in output_dir, so nothing upstream is recomputed.

Example usage:
uv run resstockpostproc/resume_export.py "s3://resstock-core/new_sampling/new_sampling_test_11_15_output" --start 4 --end 34

The output connection (and its AWS credentials) is rebuilt before each upgrade,
so refreshing an expired SSO login while this runs lets the next upgrade continue.
If an upgrade fails, the script stops and prints the --start value to resume from.
Re-exporting an upgrade overwrites its files, so a partially written upgrade is
safe to rerun.
"""

import argparse
import datetime
import logging
import sys

from resstockpostproc.metadata_and_annual_results import export_metadata_and_annual_results_for_upgrade
from resstockpostproc.utils import setup_fsspec_filesystem

logger = logging.getLogger(__name__)

# Must match the geo_exports list in process_bsb_results.export_metadata_and_annual_results
GEO_EXPORTS = [
    {"geo_top_dir": "national",
        "partition_cols": {},
        "aggregation_levels": ["in.state"],
        "data_types": ["full"],
        "file_types": ["csv", "parquet"],
    },
    {"geo_top_dir": "by_state_and_county",
        "partition_cols": {
            "in.state": "state",
            "in.nhgis_county_gisjoin": "county",
        },
        "aggregation_levels": ["in.nhgis_county_gisjoin"],
        "data_types": ["full"],
        "file_types": ["csv", "parquet"],
    },
]


def main():
    parser = argparse.ArgumentParser(description="Resume the metadata and annual results export")
    parser.add_argument("output_dir", help="Output directory of the interrupted process_bsb_results.py run")
    parser.add_argument("--start", type=int, required=True, help="First upgrade to export")
    parser.add_argument("--end", type=int, required=True, help="Last upgrade to export (inclusive)")
    parser.add_argument("--aws_profile_name", default=None)
    parser.add_argument("--write_workers", type=int, default=4)
    parser.add_argument("--slice_rows", type=int, default=200_000)
    args = parser.parse_args()

    if args.end < args.start:
        parser.error("--end must be >= --start")

    run_start = datetime.datetime.now()
    for upgrade_id in range(args.start, args.end + 1):
        tstart = datetime.datetime.now()
        logger.info(f"Resume export: upgrade {upgrade_id} of {args.start}-{args.end} {'*' * 60}")
        try:
            # Fresh connection each upgrade so newly refreshed credentials are used
            output_dir = setup_fsspec_filesystem(args.output_dir, args.aws_profile_name)
            export_metadata_and_annual_results_for_upgrade(
                output_dir,
                upgrade_id,
                GEO_EXPORTS,
                write_workers=args.write_workers,
                slice_rows=args.slice_rows,
            )
        except Exception:
            logger.exception(f"Export failed on upgrade {upgrade_id}")
            print(
                f"\nStopped at upgrade {upgrade_id}. Upgrades {args.start}-{upgrade_id - 1} finished.\n"
                f"Resume with: --start {upgrade_id} --end {args.end}",
                file=sys.stderr,
            )
            sys.exit(1)
        logger.info(
            f"Finished upgrade {upgrade_id} in {(datetime.datetime.now() - tstart).total_seconds() / 60:.1f} min"
        )

    logger.info(
        f"Exported upgrades {args.start}-{args.end} in "
        f"{(datetime.datetime.now() - run_start).total_seconds() / 3600:.1f} h"
    )


if __name__ == "__main__":
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(name)s %(levelname)s: %(message)s",
    )
    main()
