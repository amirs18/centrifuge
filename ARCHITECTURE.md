# Centrifuge architecture

## Blood research

Centrifuge targets Anomaly's Blood 0.0.26. Namespaces and qualified references replace import statements. Package and workspace manifests declare dependency edges and host capabilities. Typed `needs` and `fails` rows express services and errors. An unmarked declaration is public in this release. Explicit `priv` free functions are visible by bare name to sibling files in the same package and namespace, while explicitly private methods are file-scoped. [Blood package guide](https://github.com/anomalyco/blood/blob/v0.0.26/docs/guide/packages.md)

The compiler is written in Blood. Its `blood.parse_lex` and `blood.parse_scoped` functions are compiler-internal definitions. The surface AST, ingest, resolver and checker are separate parts of the compiler source tree and the release exposes no supported frontend package. The first-party `syntax` package provides a line-oriented highlighting lexer. Centrifuge uses its own token lexer and structural parser to keep the executable self-contained. This choice can be revisited if Blood ships a frontend library. [Compiler syntax](https://github.com/anomalyco/blood/tree/v0.0.26/compiler/syntax) · [Highlighting lexer](https://github.com/anomalyco/blood/tree/v0.0.26/pkg/syntax)

Blood's standard library provides filesystem listing and metadata through `std.sys.Fs`, command-line arguments through `std.sys.Env`, collections through `Vec`, `Map`, and `Set`, JSON serialization through `std.json`, and task scheduling through `std.tasks`. The default frontend runs serially. `--jobs` wires Blood’s task pool to process contiguous source batches and restores their original order before analysis. The official EasyRacer example demonstrates capability declarations, native entry points, and failure handling. Built-in `test` blocks are discovered in sibling test files and run with `blood test`. [Standard library](https://github.com/anomalyco/blood/tree/v0.0.26/std) · [EasyRacer](https://github.com/anomalyco/blood/tree/v0.0.26/examples/easyracer)

## Pipeline

Discovery produces a sorted list of source paths. The frontend tokenizes each source once, records locations and extracts function spans. Complexity and duplication consume the same parsed files. Scoring consumes their metrics, and reporters consume the resulting report. CLI and filesystem effects stay at the edge.

The initial frontend recognizes declaration and delimiter structure. Semantic conclusions require a later symbol-resolution phase. Syntax coverage and metric limitations are documented with their associated rules.

## Source-level resolution

The resolver indexes uniquely named functions and resolves bare names in the current namespace or fully qualified names across namespaces. It records reference counts, direct calls and unique known callers. It skips recognized shadowing bindings and ambiguous declarations. Namespace edges reflect resolved source references, so package manifest dependencies, method dispatch, implicit compiler-generated edges, and calls inside interpolations are outside the graph's coverage. Public declarations and recognized potential indirect references remain live for dead-code analysis.


## Architecture, cache, and outputs

The graph analyzer builds forward and reverse adjacency lists and finds strongly connected namespace components with iterative depth-first searches. Reporting runs after metrics aggregation and consumes one structured report. Native JSON and SARIF use standard-library serialization. Graph exports use synthetic node identifiers to avoid conflating names with output syntax.

The optional cache stores a versioned copy of the structural frontend data using a content fingerprint as its lookup key. Every hit verifies the full source and checks token and function ranges. The cache writes entries atomically and discards malformed entries on read. Semantic graphs, metrics and scores are rebuilt from the current inputs, so editing one file avoids parsing unchanged files without retaining stale cross-file conclusions.
