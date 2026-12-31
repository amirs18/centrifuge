---
name: centrifuge
description: Use Centrifuge to review or refactor Blood code. Apply when investigating duplication, complex functions, caller impact, dead code, namespace dependencies, or health regressions in a Blood repository.
license: MIT
---

# Analyze Blood code with Centrifuge

Use Centrifuge to narrow the search to specific source spans or named callers. Read those declarations and call sites before proposing edits. Use the project's Blood checks and tests to verify behavior.

## Start with the right scope

1. From the project root, identify the relevant Blood package, source directory, or file. Use the full project scope for a caller or namespace review when references can cross packages. Preserve the project's Centrifuge config and exclusions.
2. Run `centrifuge --version`. Use an existing local `./centrifuge` if the project provides one. If neither is available, use the [official install instructions](https://github.com/amirs18/centrifuge#install). Installing this skill provides the workflow. The CLI is installed separately.
3. Pick a command based on the question. Replace `src` with the actual scan root. Add `--output PATH` to save JSON outside the source tree when the report is large.

| Question | Command | Read first |
| --- | --- | --- |
| What should I review? | `centrifuge check src --format json` | `diagnostics`, `health`, `totals` |
| Which implementations could share code? | `centrifuge dupes src --format json` | `clone_families`, `structural_similarities` |
| Who calls a function? | `centrifuge reuse src --format json` | `symbols`, `graph.calls` |
| Which control flow is hard to follow? | `centrifuge complexity src --format json` | `files[].functions[].metrics` |
| Can a declaration be removed? | `centrifuge dead-code src --format json` | `diagnostics` and the relevant source references |
| Which namespaces are coupled? | `centrifuge architecture src --format json` | `architecture.cycles`, `architecture.modules`, `graph.dependencies` |

## Turn evidence into a change

- Read each finding's `path`, `span`, `rule_id`, `confidence`, and `evidence`. Source lines and columns are one-based. File paths and symbol IDs are scoped to the report.
- For a clone, inspect every `occurrences[]` span. Check whether differences in literals, error handling, effects, and caller expectations are meaningful. Extract shared behavior when the callers have the same contract. Estimates of removable lines can overlap across clone families.
- For caller impact, find the target in `symbols` by namespace, name, and source location. Filter `graph.calls` where `callee` equals its `id`, then join each `caller` to `symbols[].id`. Call edges provide counts and identities. Read the named caller bodies and check actual references in source, including test and indirect references.
- Use complexity findings to choose the branch or responsibility to simplify. Treat low-confidence similarities and dead-code candidates as review leads. Check public API usage, dispatch, generation, and callers outside the scan before deleting anything.
- Keep edits focused on the user's objective. If asked to review, report the evidence and suggested change. If asked to refactor, preserve behavior and run the relevant native tests.

## Compare before and after

Capture the baseline before editing, then rerun with the same binary, working directory, scope, config, exclusions, minimum token count, and minimum severity. In this example `reports` is a directory outside the scanned `src` tree.

```sh
mkdir -p reports
centrifuge check src --format json --output reports/before.json
# Apply the requested change and run the project's Blood checks and tests.
centrifuge check src --baseline reports/before.json --format json --output reports/after.json
```

Inspect `comparison.health_delta`, `comparison.duplication_percentage_point_delta`, new high-severity findings, and any new cycles. Check whether a reported added or removed diagnostic merely moved when earlier source shifted. Report the affected symbols or spans, the relevant metric deltas, and the verification performed.

Exit code 0 means analysis succeeded and configured gates passed. Code 1 means a gate failed. Code 2 indicates a configuration, execution, or frontend error. If `totals.parse_errors` is nonzero or health is unavailable, investigate coverage and run the project's `blood check` before interpreting results. Centrifuge performs structural analysis. Its observed call graph can omit indirect references.
