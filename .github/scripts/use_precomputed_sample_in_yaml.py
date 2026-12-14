"""
Script to switch a project yaml file to a precomputed sample for CI.

Usage: python use_precomputed_sample_in_yaml.py <yaml_file> <sample_file> <n_buildings_represented>

Example: python use_precomputed_sample_in_yaml.py project_national/sdr_upgrades_amy2018.yml \
    resources/sdr_minimal_buildstock.csv 139647020

The committed project file uses the residential_stratified sampler, as a production run does. The
stratified sampler is too large to run in CI, so the GitHub workflow uses this script to swap in the
minimal buildstock from the sdr-options-analysis job instead. The precomputed sampler gives every
building the flat weight n_buildings_represented / n_datapoints, so it needs
baseline:n_buildings_represented, which the stratified sampler rejects. The sample file path is
relative to the project directory, as in the sampler args.

It leaves postprocessing:publish_annual_results off, as the committed project file has it. Like a
production run, CI publishes in a separate buildstock_local --publishannualonly run, which ignores
that flag and starts no dask cluster, so the publication does not compete with the cluster for
memory. buildstockbatch publishes a precomputed sample as stratified, allocating its buildings to
the housing unit catalogue, so the flat weight above is not the published one.

It also sets postprocessing:publication:null_building_threshold to 1. The committed threshold
rejects a publication in which more than a small fraction of the catalogue finds no building,
which suits a production sample. The minimal buildstock has only a few dozen buildings, so most
of the catalogue finds none, and CI would always be rejected. With the threshold at 1 the
publication still writes allocation_miss_report.parquet and logs the miss fraction, but goes on
to publish.
"""

import sys

import yaml

file_path, sample_file, n_buildings_represented = sys.argv[1], sys.argv[2], int(sys.argv[3])

with open(file_path, "r") as f:
    data = yaml.safe_load(f)

old_type = data["sampler"]["type"]
data["sampler"] = {"type": "precomputed", "args": {"sample_file": sample_file}}
data.setdefault("baseline", {})["n_buildings_represented"] = n_buildings_represented
publication = data.setdefault("postprocessing", {}).setdefault("publication", {})
old_threshold = publication.get("null_building_threshold")
publication["null_building_threshold"] = 1
print(
    f"Replaced the {old_type} sampler in {file_path} with precomputed {sample_file} and "
    f"n_buildings_represented {n_buildings_represented}, and null_building_threshold "
    f"{old_threshold} with 1"
)

with open(file_path, "w") as f:
    yaml.dump(data, f, default_flow_style=False, sort_keys=False)
