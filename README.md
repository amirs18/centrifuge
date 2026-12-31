<p align="center">
  <img src="docs/centrifuge.png" width="112" height="112" alt="Centrifuge rotor">
</p>

<h1 align="center">Centrifuge</h1>

<p align="center">Find duplicate code, trace callers, and catch architecture regressions in Blood.</p>

<p align="center">
  <a href="https://github.com/amirs18/centrifuge/releases/latest">Download</a> ·
  <a href="#use-it-with-a-coding-agent">Agent skill</a> ·
  <a href="docs/metrics.md">Metrics</a> ·
  <a href="benchmarks/agents/README.md">Agent benchmarks</a>
</p>

[Try the Vein caller-lookup demo](docs/vein-callers.md) to see how Centrifuge helps review a signature change.

![Terminal demo of the one-command install, Centrifuge scanning its own Blood source, and a JSON clone report with a coding-agent prompt](docs/demo.gif)

[![Listed on blood.so](https://blood.so/badges/amirs18--centrifuge.svg)](https://blood.so/project/amirs18--centrifuge/)

## Install

With Blood on your `PATH`, install Centrifuge from any directory.

```sh
curl -fsSL https://github.com/amirs18/centrifuge/releases/download/v0.1.7/install.sh | sh
```

The installer fetches the pinned Blood package, builds it locally, and installs `centrifuge` into `~/.local/bin`. If that directory is already on your `PATH`, run `centrifuge --help` immediately. Otherwise add it once with `export PATH="$HOME/.local/bin:$PATH"`. To choose a different install directory, replace `| sh` with `| sh -s -- /path/to/bin`. [Installer source](scripts/install.sh)

Download and extract the native archive for macOS ARM64, Linux x86-64 or ARM64, or Windows x86-64 or ARM64. Run `./centrifuge --help` on macOS or Linux, or `.\centrifuge.exe --help` in Windows PowerShell. The release includes SHA-256 checksums for the archives. [GitHub releases](https://github.com/amirs18/centrifuge/releases/latest)

Build from source with Blood 0.0.26.

```sh
git clone https://github.com/amirs18/centrifuge.git
cd centrifuge
blood build centrifuge_app.main --release -o centrifuge
```

### Install the CLI from a Blood package

Install the CLI package inside a Blood project. If your manifest sets a `caps` list, include `.Fs`, `.Env`, `.Process`, `.Stdio`, and `.Scheduler`.

```sh
blood pkg add github:amirs18/centrifuge@v0.1.7 \
  --path cmd --name centrifuge_cli --caps Fs,Env,Process,Stdio,Scheduler

cli="$(blood pkg info centrifuge_cli --format=tty | sed -n 's/^  cached: //p')/bin/centrifuge"
sh "$cli" --install-to "$HOME/.local/bin"
export PATH="$HOME/.local/bin:$PATH"

centrifuge health src
centrifuge check src --format json
```

Blood 0.0.26 adds the package to your project. The one-time runner step builds the executable locally from locked sources and installs it to the chosen directory. It replaces an existing `centrifuge` executable there. Keep that directory on your `PATH` to use `centrifuge` in future shells. To run without installing a binary, use `sh "$cli" health src` from the project root.

### Add the library to a Blood project

Add the analysis library on its own when you want to call Centrifuge from Blood code.

```sh
blood pkg add github:amirs18/centrifuge@v0.1.7 --path src --name centrifuge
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
./centrifuge src
./centrifuge health src
./centrifuge duplication src --min-tokens 30
./centrifuge reuse src
./centrifuge graph src --format mermaid --output dependencies.mmd
```

| Goal | Command |
| --- | --- |
| Find functions that could be simplified | `centrifuge complexity src` |
| Review unused private definitions | `centrifuge dead-code src` |
| Review namespace cycles and boundaries | `centrifuge architecture src` |
| Send findings to your CI tooling | `centrifuge check src --format sarif -o findings.sarif` |
| Audit files changed on your branch | `centrifuge audit src --changed-since origin/main` |
| Fail CI below a health score | `centrifuge audit src --fail-under 80` |

Omit the command for a combined text report with sections for dead code, duplication, and complexity. The default analysis is `check`. Use either `duplication` or `dupes`, `--format human` or `--format text`, and `-o`, `--output-file`, or `--output`.

Commands accept directories or individual `.blood` files. Repeat `--exclude` for root-relative paths or basenames. Exit codes are **0** for success, **1** for a failed gate, and **2** for execution or frontend errors. The structural frontend provides analysis metrics. Use `blood check` to validate language correctness.

## Use it with a coding agent

Install the Centrifuge skill for your agent.

```sh
npx skills add amirs18/centrifuge --skill centrifuge
```

The skill covers clone review, caller lookup, and before-and-after verification. It uses the Centrifuge CLI installed above. [Read the skill](skills/centrifuge/SKILL.md)


Generate a JSON report for the agent. The fixture below produces one clone family with source locations.

```sh
./centrifuge dupes fixtures/clones --min-tokens 15 --format json --output clones.json
```

> Read `clone_families` in `clones.json`. Inspect each occurrence in the source and identify which behavior must remain configurable. Extract a shared helper only if the callers can keep their existing behavior. Run the native tests and compare the clone report before and after.

For an impact review, run `centrifuge reuse src --format json`. Ask the agent to join `graph.calls` to `symbols` by ID and verify the named call sites before changing a function signature. The [agent benchmark](benchmarks/agents/README.md#example-agent-lookup) demonstrates this on Vein.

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

`audit --changed-since REF` requires Git. It uses the merge base of `REF` and `HEAD` and includes committed, staged, unstaged, and untracked changes that pass source discovery. It analyzes the selected project for cross-file context and shows findings located in changed files, clone groups with a changed occurrence, and any frontend errors. Per-function complexity gates check changed files. Project health, duplication percentage, cycle gates, and saved baselines use the full selected scope. An audit with no changed Blood files exits successfully.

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

## License

Centrifuge and its agent skill are available under the [MIT License](LICENSE).
