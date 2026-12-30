# Metrics

## Source coverage

Locations use one-based lines and byte columns, zero-based byte offsets, and half-open spans. A separate one-based UTF-16 column supports SARIF and editor clients. The lexer counts physical lines without a synthetic line after a final newline. Code lines contain at least one non-comment token. Multiline literals cover every line they span.

The structural parser extracts named functions with brace bodies, including dotted method names, generic parameters, and effect capability rows. It recognizes string interpolation boundaries and treats each complete literal as one token. It excludes function declarations without a brace body, intrinsic bindings, and test blocks from function metrics. It detects malformed delimiters and some malformed tokens and literals. Full grammar and expression validation are the Blood compiler’s responsibility.

## Complexity and maintainability

- Cyclomatic complexity is one plus occurrences of `if`, `while`, `for`, `&&`, `||`, `??`, `catch` and `?` inside the body, plus each identified direct match arm after the first. This is a token approximation of control flow.
- Cognitive complexity adds one plus current decision nesting for each control construct, one for a plain `else` or `else if`, and one for each recognized sequence of same-operator boolean conditions. The score derives nesting from the following block and can undercount or overcount expression-heavy headers.
- Nesting depth is maximum brace nesting inside the body. Expression blocks and constructor braces count.
- Function length measures physical lines from the `fn` token through the closing brace. Parameter count counts top-level parameters, and return count counts explicit `return` tokens.
- Branch density is decision tokens divided by function length.
- Halstead operators are body keywords and punctuation excluding grouping delimiters, commas, semicolons and colons. Operands are identifiers and literals. Volume is total operators plus operands, multiplied by `log2(distinct operators + distinct operands)`. Vocabulary of size zero or one yields volume zero.
- Maintainability Index is `100 * max(0, 171 − 5.2 ln(max(1, volume)) − 0.23 cyclomatic − 16.2 ln(length)) / 171`. Function reports retain the unrounded measurement.
- `CF101` flags functions at cyclomatic complexity 10 and uses high severity at 20.

## Duplication

The detector generates rolling fingerprints over function-body token windows. The rolling window incorporates the distance to each identifier’s preceding occurrence within the same window, so consistent renames produce the same fingerprint. Windows must contain an operation token to seed a clone. Matching fingerprints are verified token by token. The verifier requires a consistent, one-to-one identifier rename and equal literal kinds. It extends matches to the right within function boundaries and rejects overlapping copies in the same function. Whitespace and comments have no effect. Short repetitive patterns must also pass a minimum diversity and operation check.

Families group greedily by the first matching anchor and extended length. Matching copies can differ in spelling while sharing a family. `exact_to_first` distinguishes each copy's relation to the anchor. The greedy search can report overlapping families and can miss some nested or longer alternatives. The estimated removable lines sum token-bearing lines in secondary copies within each family. Treat each family estimate independently because estimated reductions can overlap.

`CF202` reports structurally similar functions with the same normalized whole-body token sequence and different identifier relationships. Candidates must contain at least two recognized decision tokens and at least 20 tokens. These low-confidence comparisons are separate from clone families and contribute no duplicated lines.

Duplicated lines count the union of token-bearing lines across all clone occurrences, including the anchor. Duplication percent divides that union by code lines in the same scope. A function's duplication score uses line coverage within its source span.

## Health scores

Each component is in the range 0–100.

- Maintainability is the rounded mean of function Maintainability Index values.
- Complexity is `max(0, 100 − floor(5 × sum(max(0, cyclomatic − 5)) / function_count))`.
- Duplication health is the rounded value of `100 − duplication percent`.
- Modularity is `max(0, 100 − floor(5 × sum(max(0, fan_out − max_fan_out)) / namespace_count))`. The default fan-out limit is 10.
- Dependency health is `round(100 − 100 × cyclic_namespaces / namespace_count)`.
- Dead-code health is `round(100 − 100 × unused_private_functions / function_count)`. It reflects observed private function candidates, independent of findings about local bindings or statements.
- Observed reuse is the rounded percentage of resolved calls to functions with two or more distinct known callers. Calls are attributed to the callee's file and namespace. The score is unavailable with zero observed calls.
- Overall health averages the applicable components, rounded to the nearest integer. Observed reuse is descriptive and carries no weight in the overall score. Aggregates compute component scores from raw inputs.

Namespace-based scores apply at project and module scope. Dead-code and reuse scores apply at project, module, and file scope. Scores are unavailable for scopes with no measured functions or recognized frontend errors. JSON uses null for unavailable scores. The current formulas are a versioned policy and may change as semantic analyzers are added.

## Reuse and dead code

Reuse metrics count observed references independently of clone detection. A direct call is a resolved function reference followed by a call argument list. The resolver counts calls from each known named caller separately, counts unique callers once, and records how many invocations cross namespace boundaries. An indirect reference contributes to references without contributing to call counts. A single-use candidate is a private free function with one known named caller and exactly one observed call and reference. The reuse score describes observed sharing.

- `CF301` flags explicitly private free functions with no other spelling occurrences in the scan. Public functions, entry names, methods, likely generated references, and names mentioned inside interpolated literals are retained.
- `CF302` applies similarly to explicitly private types and constants.
- `CF303` reports simple `let` bindings with no other identifier occurrences in the body. Destructuring, deliberate underscore names, and bodies with opaque interpolation or metaprogramming are excluded.
- `CF304` reports statements immediately following an unconditional `return` with an explicit semicolon in the same block.

These source checks cover a conservative subset of dead code. Whole-program reachability, package manifest usage, and compiler-expanded references remain separate work. Blood uses namespace-qualified references in place of source import declarations.


## Architecture and Blood capabilities

Namespace fan-in and fan-out count distinct incoming and outgoing neighbors. Instability is fan-out divided by total in- and out-degree, and is null for an isolated namespace. `CF401` reports one strongly connected component per circular dependency and supplies a concrete cycle. `CF402` flags namespaces exceeding the configured fan-out limit. `CF403` reports dependency edges that match a configured forbidden pair. Rules match exact namespaces and their dot-separated descendants. `CF404` flags an instability increase of at least 0.35 on an edge when the source has at least three incoming dependencies. `CF405` flags namespaces with at least 60 measured functions and at least 12 incident edges. Both rules use observed source edges as review evidence.

Function metrics count explicitly named entries in brace-delimited `needs` and `fails` rows, token-visible `provide` and `catch` forms, and explicit `.clone()` calls. `CF501` draws attention to five or more declared services or five or more combined `provide` and `catch` forms. This is orchestration evidence, without inferring whether a capability is unnecessary or a copy is expensive. Actual effect propagation, ownership flow, and method dispatch require compiler semantic data.


## Finding order

Findings sort by severity, then the rule’s measured priority. Complexity priority is twice cyclomatic plus cognitive complexity. Clone priority is estimated removable lines. Other rules use a relevant raw count when available. Priority represents an ordering inside a severity level. Text reports show the first 20 findings and JSON and SARIF retain the full filtered set.
