# Coding-agent benchmark

Three source-triage tasks use pinned commits of Blood Web, batatui, and Vein. The tasks ask for a same-file duplicate, a cross-file reuse opportunity, and the named direct callers of a function whose signature might change. The expected file, symbol, and line ranges or caller sets are in [cases.json](cases.json). The clone answers were checked against both source regions. Vein's answer was checked against every qualified call site, with test blocks excluded.

The harness runs the same Codex model and reasoning effort in fresh, read-only copies of each source tree. The control has ordinary local search tools. The assisted arm has the same tools plus the released Centrifuge binary. Each trial alternates which arm goes first. The verifier scores the structured answer and records shell calls, model token counts, wall time, and observed Centrifuge invocation. Repeated runs can differ with model sampling and service latency.

This pilot measures discovery and triage. Applying refactors and proving their behavior is a separate evaluation.

## Reproduce

Clone the three case repositories into a corpus directory using the checkout names and exact commits in [cases.json](cases.json). Build Centrifuge, then run the benchmark with a signed-in Codex CLI and Python 3.10 or newer.

```sh
python3 benchmarks/agents/run.py ./centrifuge /path/to/corpus results.jsonl --repeats 2
```

The runner copies committed Blood source files into disposable directories. Python is used only by the benchmark harness.

## Results

The pilot used Codex CLI 0.180.0, `gpt-6.2-sol` at low reasoning effort, and two trials per task and arm. The Centrifuge binary came from [the initial project commit](https://github.com/amirs18/centrifuge/commit/de6fd2d). [Per-trial results](results.jsonl)

| Arm | Correct | Median wall time | Median shell calls | Median model input tokens |
| --- | ---: | ---: | ---: | ---: |
| Standard search | 5/6 | 12.38 s | 4 | 63,509 |
| With Centrifuge | 6/6 | 17.88 s | 5 | 67,336 |

Centrifuge was invoked in all six assisted attempts. Both arms found the same-file and cross-file clones in both trials. On one Vein trial the control attributed the call to `Audible.add`. Centrifuge's caller IDs helped the assisted agent tie the call to its actual enclosing declaration, `Audible.finish_side`. The assisted arm took longer and used more input tokens in this pilot. Six answers per arm give a small, task-specific sample.

## Example agent lookup

Run this from the pinned Vein checkout. It projects the JSON down to the callee and its named callers before the agent reads it.

```sh
centrifuge reuse . --format json |
  jq '
    . as $report
    | (.symbols | map(select(.module == "audio" and .name == "split")) | first) as $callee
    | [$report.graph.calls[] | select(.callee == $callee.id) | .caller] as $ids
    | $report.symbols
    | map(select(.id as $id | $ids | index($id)))
    | map({function: .name, file: .path, line: .span.start.line})
  '
```
