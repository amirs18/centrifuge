<img src="docs/centrifuge.svg" alt="Centrifuge icon" width="64" align="right">

# Centrifuge

Centrifuge is a deterministic static analyzer for Anomaly's Blood language, written in Blood.

**Inspired by [Fallow](https://github.com/fallow-rs/fallow).** Credit to the Fallow project and its contributors for the code-health workflow that shaped Centrifuge's approach to duplication, dead code, complexity, architecture, and actionable reports.

See [the roadmap](ROADMAP.md) for progress, [the architecture](ARCHITECTURE.md) for the analysis pipeline, and [the metrics reference](docs/metrics.md) for score definitions.

## Build and run

Install Blood 0.0.26 before building the native executable. [Official release](https://github.com/anomalyco/blood/releases/tag/v0.0.26)

```sh
blood build --release -o centrifuge
./centrifuge health ./src
./centrifuge dupes --path ./src --min-tokens 50
./centrifuge check --format json --output report.json
./centrifuge audit --fail-under 80
```

Download the platform archive from the [GitHub releases](https://github.com/amirs18/centrifuge/releases), or build from source as above.

The CLI runs `check` by default. Run `./centrifuge --help` for the current commands and options. It accepts regular `.blood` files and directories. Directory discovery skips hidden entries, symlinks, `build`, `fixtures`, and package/workspace manifests. Point directly at a fixture directory to analyze it. Repeat `--exclude` for root-relative paths or basenames.

Exit status is **0** when analysis succeeds and configured gates pass, **1** when a gate fails, and **2** for invalid usage, unreadable inputs, or recognized frontend errors. Recognized frontend errors produce source diagnostics and suppress the affected health scores. The structural frontend is suitable for metrics. Use `blood check` for language validity.

The [version 1 JSON Schema](docs/report.schema.json) describes the report envelope. It carries `schema_version`, project totals, per-module and per-file health, named function metrics, diagnostics, and clone families. Find the metric formulas and frontend coverage in [the metrics reference](docs/metrics.md).

`reuse` lists observed calls, unique callers, and cross-namespace use. `dead-code` reports conservative source findings. `architecture` lists observed namespace dependencies. `graph` exports the resolved dependency graph as Mermaid, DOT, or JSON.

```sh
./centrifuge reuse src
./centrifuge dead-code src
./centrifuge graph src --format mermaid --output dependencies.mmd
```


## Configuration and CI

Run `./centrifuge init` to create `centrifuge.json`. Centrifuge looks for this file at the scanned root or beside an explicitly scanned source file. `--config PATH` selects another file. A forbidden dependency applies to both named namespaces and their descendants.

```json
{
  "max_fan_out": 10,
  "forbid_dependencies": [
    {"from_namespace": "app.domain", "to_namespace": "app.web"}
  ],
  "min_health": 75,
  "max_duplication_percent": 15,
  "max_function_complexity": 30,
  "no_cycles": true
}
```

Use `--baseline report.json` with `check`, `health`, or `audit` to get health and duplication deltas, added and removed diagnostic IDs, new high-severity findings, and new cyclic components. Generate the baseline from the same scan scope, clone threshold, and severity settings. The optional `no_new_cycles`, `no_new_high_severity`, and `no_health_regression` configuration gates require a baseline. `--fail-under` overrides a configured `min_health`.

```sh
./centrifuge check src --format json --output baseline.json
./centrifuge audit src --baseline baseline.json --format sarif --output results.sarif
./centrifuge check src --jobs 4 --cache .centrifuge-cache --verbose
```

SARIF reports follow [SARIF 2.1.0](https://docs.oasis-open.org/sarif/sarif/v2.1.0/sarif-v2.1.0.html). Parallel workers preserve source order. The opt-in frontend cache is local, stores source text, and reuses parsed files by verified content. Use a trusted directory. See [benchmarks](benchmarks/README.md) for measured costs and hardware.

## Evaluation

See the [repository corpus results](benchmarks/corpus.md) for runs against external Blood projects and the [coding-agent benchmark](benchmarks/agents/README.md) for the paired source-triage tasks.
