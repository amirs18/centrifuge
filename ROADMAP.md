# Roadmap

## Milestone 1 · Working MVP

- [x] Research Blood syntax, tooling, compiler frontend, and standard library.
- [x] Native CLI and deterministic source discovery.
- [x] Lexer, structural parser, function extraction, and source locations.
- [x] Basic complexity metrics and explainable health scoring.
- [x] Token-based duplication detection and clone reports.
- [x] Terminal and versioned JSON reporting.
- [x] Automated tests and self-analysis.

## Milestone 2 · Semantic analysis

- [x] Conservative source-level symbol and reference resolution.
- [x] Direct call graph and namespace dependency graph.
- [x] Conservative dead-code detection.
- [x] Reuse metrics and graph exporters.

## Milestone 3 · Advanced analysis

- [x] Whole-body structural similarity and expanded complexity metrics.
- [x] Architecture rules and recommendations.
- [x] Blood-specific service and failure row metrics with an orchestration advisory.

## Milestone 4 · Production readiness

- [x] Content-based cache and performance profiling.
- [x] Configuration, quality gates and baseline comparisons.
- [x] SARIF, release builds, and performance results with hardware details.


## Remaining depth and release work

- [ ] Compiler-complete syntax and semantic resolution, including generated declarations, local scopes, method dispatch, package edges and full reachability.
- [ ] Control-flow-based complexity, typed effect propagation, and ownership or copying diagnostics backed by semantic evidence.
- [ ] Broader structural similarity across edits that change the body shape and refactoring estimates across overlapping families.
- [ ] More real-project benchmark runs near the target sizes, release packaging across supported platforms, and downstream SARIF consumer testing.

## Publication and external evaluation

- [x] Publish the public source repository and submit it to the Blood.so directory.
- [x] Scan pinned external Blood repositories and verify a baseline gate against a controlled change.
- [x] Run paired coding-agent discovery trials and publish their outcomes.
- [x] Fix the clone-seeding slowdown found on the external corpus.
