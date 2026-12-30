<p align="center">
  <img src="docs/centrifuge.png" width="112" height="112" alt="Centrifuge rotor">
</p>

<h1 align="center">Centrifuge</h1>

<p align="center">Find duplicate code, trace callers, and catch architecture regressions in Blood.</p>

<p align="center">
  <a href="https://github.com/amirs18/centrifuge/releases/latest">Download</a> ·
  <a href="https://blood.so/project/amirs18--centrifuge/">Blood.so</a> ·
  <a href="docs/metrics.md">Metrics</a> ·
  <a href="benchmarks/agents/README.md">Agent benchmarks</a>
</p>

![Centrifuge scans three Blood files, finds a clone family, and filters the result to JSON an agent can inspect](docs/demo.gif)

## Install

Download the native archive for macOS ARM64 or Linux x86-64, extract it, and run `./centrifuge --help`. The release ships checksums for both archives. [GitHub releases](https://github.com/amirs18/centrifuge/releases/latest)

Build from source with Blood 0.0.26.

```sh
git clone https://github.com/amirs18/centrifuge.git
cd centrifuge
blood build centrifuge_app.main --release -o centrifuge
```

### Run the CLI through Blood

Install the CLI source into your Blood project. If your manifest sets a `caps` list, include `.Fs`, `.Env`, `.Stdio`, and `.Scheduler`.

```sh
blood pkg add github:amirs18/centrifuge@v0.1.2 \
  --path cmd --name centrifuge_cli --caps Fs,Env,Stdio,Scheduler
```

Add this launcher as `src/centrifuge.blood`, or place it in your package's configured source directory. Blood 0.0.26 requires the consuming project to own this entry point and provide the worker pool.

```blood
namespace centrifuge_app

pub fn main() -> u8 needs { std.sys.Env, std.sys.Fs, std.sys.Stdio } {
    provide { std.tasks.PoolTasks } { centrifuge_cli.launch() }
}
```

```sh
blood run centrifuge_app.main -- health src
blood run centrifuge_app.main -- check src --format json
```

Blood compiles and runs the CLI from the fetched package. To create a standalone executable from the same project, run `blood build centrifuge_app.main --release -o centrifuge`.

### Add the library to a Blood project

Add the analysis library on its own when you want to call Centrifuge from Blood code.

```sh
blood pkg add github:amirs18/centrifuge@v0.1.2 --path src --name centrifuge
```

Parse and analyze source text inside your own program. These calls require no host capabilities.

```blood
namespace demo

pub fn main() -> u8 {
    let file = centrifuge.frontend.parse("sample.blood",
        "namespace demo\npub fn twice(n: u64) -> u64 { n + n }")
    let report = centrifuge.analysis.run([file], "check", 30, "info")
    if report.totals.functions == 1 && report.totals.parse_errors == 0 { 0 } else { 1 }
}
```

## Quick start

```sh
./centrifuge health src
./centrifuge dupes src --min-tokens 30
./centrifuge reuse src
./centrifuge graph src --format mermaid --output dependencies.mmd
```

| Goal | Command |
| --- | --- |
| Find functions that could be simplified | `centrifuge complexity src` |
| Review unused private definitions | `centrifuge dead-code src` |
| Review namespace cycles and boundaries | `centrifuge architecture src` |
| Send findings to your CI tooling | `centrifuge check src --format sarif --output findings.sarif` |
| Fail CI below a health score | `centrifuge audit src --fail-under 80` |

The default command is `check`. Commands accept directories or individual `.blood` files. Repeat `--exclude` for root-relative paths or basenames. Exit codes are **0** for success, **1** for a failed gate, and **2** for execution or frontend errors. The structural frontend provides analysis metrics. Use `blood check` to validate language correctness.

## Use it with a coding agent

Give the agent a small, actionable slice of the report. This demo uses a fixture in this repository and returns one clone family with exact source locations.

```sh
./centrifuge dupes fixtures/clones --min-tokens 15 --format json |
  jq '.clone_families[0] | {kind, token_count, occurrences: [.occurrences[] |
      {path, line: .span.start.line}]}'
```

> Review the clone family from Centrifuge. Read each occurrence, explain which behavior must remain configurable, and extract a shared helper only if the callers can keep their existing behavior. Run the native tests and compare the clone report before and after the change.

For an impact review, run `centrifuge reuse src --format json`. Join `graph.calls` to `symbols` by ID, then have the agent verify the named call sites before changing a function signature. The [agent benchmark](benchmarks/agents/README.md#example-agent-lookup) shows the full `jq` query on Vein.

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

## Public repository health

These are snapshots from eight pinned public Blood repositories. Scores reflect Centrifuge's default rules, the files in each scan, and the pinned source revision.

| Repository | Physical lines | Health / 100 | Duplicated code | Observed cycles |
| --- | ---: | ---: | ---: | ---: |
| [Bloodshot](https://github.com/anomalyco/bloodshot) | 501,031 | 85 | 23.94% | 1 |
| [Blood Browser](https://github.com/context-dot-dev/blood-browser) | 369,651 | 86 | 20.25% | 1 |
| [Napkin Canvas](https://github.com/rassul-red/napkin-canvas) | 237,486 | 89 | 10.69% | 0 |
| [Blood Web](https://github.com/anomalyco/blood-web) | 54,304 | 86 | 32.02% | 0 |
| [Vein](https://github.com/AidenGeunGeun/Vein) | 25,028 | 93 | 4.78% | 0 |
| [BloodDesk](https://github.com/dafenxz0/blooddesk) | 14,202 | 86 | 22.06% | 0 |
| [Blood Watch](https://github.com/anomalyco/blood-watch) | 13,080 | 89 | 13.59% | 0 |
| [batatui](https://github.com/orhun/batatui) | 6,684 | 91 | 7.00% | 0 |

[Scan methodology and timings](benchmarks/corpus.md) · [Pinned commits](benchmarks/corpus.tsv) · [Score formulas](docs/metrics.md)


See the [repository corpus results](benchmarks/corpus.md) for runs against external Blood projects and the [coding-agent benchmark](benchmarks/agents/README.md) for paired source-triage and native refactoring trials.


## Credits

Centrifuge is written in Blood. [Fallow](https://github.com/fallow-rs/fallow) and its contributors inspired the code-health workflow, including duplication, dead code, complexity, architecture, and actionable reports.

[Architecture](ARCHITECTURE.md) · [Roadmap](ROADMAP.md) · [JSON schema](docs/report.schema.json) · [Contributing](CONTRIBUTING.md)
