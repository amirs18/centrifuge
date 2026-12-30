# Performance measurements

Centrifuge was built in release mode with Blood 0.0.26. The test machine was an Apple M1 Pro with 8 logical CPUs, 32 GiB RAM and macOS 26.7.3. The input was the upstream Blood source tree at tag `v0.0.26` (commit `5e39bf1`). [Source tree](https://github.com/anomalyco/blood/tree/v0.0.26)

Each run used four frontend workers, disabled the optional cache, and timed the complete CLI through JSON file output. The parser and checker figures are medians of three runs. The larger scans ran once. Peak RSS is the largest reported value across each row’s runs.

| Input | Files | Physical lines | Code lines | Wall time | Peak RSS |
| --- | ---: | ---: | ---: | ---: | ---: |
| Compiler parser | 24 | 9,221 | 7,730 | 0.02 s | 23 MiB |
| Compiler checker | 271 | 168,058 | 146,229 | 0.52 s | 341 MiB |
| Compiler subset | 1,424 | 1,037,833 | 900,936 | 23.34 s | 1.87 GiB |
| Full compiler | 2,371 | 1,852,101 | 1,613,069 | 36.38 s | 3.19 GiB |

The parser timings ranged from 0.02 to 0.36 seconds. The compiler subset excluded the `drive`, `llvm`, `check`, and `emit` directories. All four inputs completed with zero reported frontend errors.

On the checker input, a separate cold cache run took 0.73 seconds and a warm run took 0.57 seconds with 271 hits. Both emitted byte-identical reports to the uncached run. The warm cache saved lexing but provided no end-to-end speedup on this input.

Reproduce the four scans from a checkout of Blood’s release tag. The benchmark script uses `jq` to summarize counts.

```sh
blood build centrifuge_app.main --release -o centrifuge
benchmarks/run.sh ./centrifuge /path/to/blood 4
```
