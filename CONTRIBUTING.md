# Contributing

Use Blood 0.0.26 and the host toolchain required by the [Blood release](https://github.com/anomalyco/blood/releases/tag/v0.0.26). Keep analysis independent of filesystem, console, and environment capabilities. Use standard library APIs where possible and keep output deterministic across runs.

Run `blood check`, `blood test`, and `blood build centrifuge_app.main -o centrifuge` from the repository root. Add positive and negative examples for new rules and document their formulas, thresholds, and source of uncertainty in [the metrics reference](docs/metrics.md).

Run `tests/integration.sh` after building the CLI. It compares text and JSON goldens and tests discovery, normalized clones, malformed input, and gate exit codes. Test fixtures live outside the Blood package source directory.

Before submitting metric changes, run `./centrifuge check src --quiet` and compare the output against the current checkout. Update goldens only after reviewing metric and report changes.

The CI workflow builds and tests the pinned compiler on Linux and runs a self-analysis. Local verification of the release binary includes a byte-for-byte comparison between serial and parallel JSON, plus cache and baseline tests. Use `BLOOD_NO_VERDICT_CACHE=1 blood test` to rerun native tests without cached verdicts.
