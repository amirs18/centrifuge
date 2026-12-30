# External Blood repository evaluation

Eight clean public repositories were analyzed at the commits in [the corpus manifest](corpus.tsv). These were single end-to-end scans with four frontend workers, cache disabled, and JSON written to disk. The machine was an 8-core Apple M1 Pro with 32 GiB RAM and macOS 26.7.3. The release build used Blood 0.0.26. [Measurement records](corpus-results.jsonl)

| Repository | Files | Physical lines | Code lines | Wall time | Frontend errors |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Bloodshot](https://github.com/anomalyco/bloodshot) | 1,388 | 501,031 | 441,765 | 1.19 s | 0 |
| [Blood Browser](https://github.com/context-dot-dev/blood-browser) | 1,655 | 369,651 | 327,786 | 0.80 s | 0 |
| [Napkin Canvas](https://github.com/rassul-red/napkin-canvas) | 698 | 237,486 | 210,912 | 0.46 s | 0 |
| [Blood Web](https://github.com/anomalyco/blood-web) | 127 | 54,304 | 49,391 | 0.10 s | 0 |
| [Vein](https://github.com/AidenGeunGeun/Vein) | 139 | 25,028 | 19,821 | 0.04 s | 0 |
| [BloodDesk](https://github.com/dafenxz0/blooddesk) | 27 | 14,202 | 12,782 | 0.02 s | 0 |
| [Blood Watch](https://github.com/anomalyco/blood-watch) | 24 | 13,080 | 11,561 | 0.01 s | 0 |
| [batatui](https://github.com/orhun/batatui) | 38 | 6,684 | 6,573 | 0.01 s | 0 |

Zero frontend errors describe Centrifuge's structural scan. These runs exercised Centrifuge only. They did not compile or test the upstream applications.

## Findings from integration

- **Napkin Canvas exposed a pathological clone search.** The original full scan took 155.57 seconds. Requiring an operation token in each candidate seed cut a follow-up to 0.86 seconds and a subsequent corpus run to 0.46 seconds. The old and new scans counted 22,545 duplicated lines. The family count changed from 5,682 to 5,681. The new filter avoids building large buckets for interchangeable literal-only windows.
- **Blood Browser supported an end-to-end baseline gate.** A clean baseline audit exited 0 and wrote SARIF. Two synthetic namespaces with reciprocal calls were added to a disposable checkout. The audit reported `probe.alpha → probe.beta → probe.alpha` as a new cycle and exited 1. The upstream checkout was untouched.
- **Vein supported call-site impact analysis.** The reuse report and call graph identified four named callers of `audio.split`. Reading each qualified call site confirmed the locations and identified the calls inside test blocks.

## Reproduce

Clone each repository at the commit in [corpus.tsv](corpus.tsv) using the first column as the checkout directory name. The runner requires clean checkouts and writes raw JSON reports and timing files to the last argument.

```sh
blood build centrifuge_cli.main --release -o centrifuge
benchmarks/corpus.sh ./centrifuge /path/to/checkouts build/corpus
```

To integrate baseline gating, generate the reference JSON with the same binary, scan path, and clone threshold used for the later audit. Store the baseline outside the scanned tree or as an ordinary JSON artifact.

```sh
centrifuge check . --jobs 4 --format json --output baseline.json
printf '%s\n' '{"no_new_cycles":true}' > /tmp/centrifuge-ci.json
centrifuge audit . --jobs 4 --baseline baseline.json \
  --config /tmp/centrifuge-ci.json --format sarif --output results.sarif
```
