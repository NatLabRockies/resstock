# HPXML Schematron

The Schematron files in this directory define the rules used to validate that an HPXML file has the inputs required (or disallowed) for an OpenStudio-HPXML simulation.

- `EPvalidator.sch`: The Schematron document to edit.
- `EPvalidator_faster.sch`: Auto-generated from `EPvalidator.sch` (do not edit by hand). This is the file used at runtime; it merges rules into fewer patterns for faster validation.

## Updating the Schematron

1. Edit `EPvalidator.sch`, keeping exactly one `sch:rule` per `sch:pattern`.
2. From the repository root, run `openstudio tasks.rb update_measures` to regenerate `EPvalidator_faster.sch`.

The test `test_faster_schematron_doc_is_up_to_date` fails if `EPvalidator_faster.sch` is out of date.
