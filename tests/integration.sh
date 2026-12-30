#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
bin=${1:-./centrifuge}
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT HUP INT TERM

"$bin" health fixtures/clean --quiet > "$tmp/health.txt"
diff -u tests/health.golden.txt "$tmp/health.txt"
"$bin" check --path fixtures/clean --format json --output "$tmp/report.json"
diff -u tests/check.golden.json "$tmp/report.json"
"$bin" check fixtures/clean --format json > "$tmp/stdout.json"
cmp "$tmp/report.json" "$tmp/stdout.json"

"$bin" dupes fixtures/clones --min-tokens 15 > "$tmp/dupes.txt"
grep -Eq 'normalized, 19 tokens, 3 occurrences' "$tmp/dupes.txt"
"$bin" dupes fixtures/clones --min-tokens 15 --exclude second.blood > "$tmp/excluded.txt"
grep -Eq 'exact, 19 tokens, 2 occurrences' "$tmp/excluded.txt"

status=0
"$bin" audit fixtures/clones --min-tokens 15 --fail-under 100 > "$tmp/gate.txt" 2> "$tmp/gate.err" || status=$?
test "$status" -eq 1
grep -Eq 'Health gate failed' "$tmp/gate.err"

status=0
"$bin" check fixtures/malformed --format json > "$tmp/malformed.json" || status=$?
test "$status" -eq 2
grep -Eq '"rule_id":"CF001"' "$tmp/malformed.json"

status=0
"$bin" check fixtures/malformed --exclude unclosed.blood > "$tmp/empty.txt" 2> "$tmp/empty.err" || status=$?
test "$status" -eq 2
grep -Eq 'No Blood source files' "$tmp/empty.err"

status=0
"$bin" --format yaml > "$tmp/invalid.txt" 2> "$tmp/invalid.err" || status=$?
test "$status" -eq 2
grep -Eq 'Unsupported report format' "$tmp/invalid.err"

"$bin" graph fixtures/graph --format dot > "$tmp/graph.dot"
grep -Eq 'n0 -> n1' "$tmp/graph.dot"
"$bin" graph fixtures/graph --format mermaid > "$tmp/graph.mmd"
grep -Eq 'n0 -->\|2\| n1' "$tmp/graph.mmd"
"$bin" dead-code fixtures/graph --format json > "$tmp/dead.json"
grep -Eq '"rule_id":"CF301"' "$tmp/dead.json"

"$bin" check fixtures/clones --min-tokens 15 --jobs 1 --format json > "$tmp/serial.json"
"$bin" check fixtures/clones --min-tokens 15 --jobs 4 --format json > "$tmp/parallel.json"
cmp "$tmp/serial.json" "$tmp/parallel.json"

mkdir "$tmp/project"
cp fixtures/clean/simple.blood "$tmp/project/simple.blood"
"$bin" init "$tmp/project" > "$tmp/init.txt"
cp "$tmp/project/centrifuge.json" "$tmp/original-config.json"
status=0
"$bin" init "$tmp/project" > "$tmp/init-again.txt" 2> "$tmp/init-again.err" || status=$?
test "$status" -eq 2
cmp "$tmp/original-config.json" "$tmp/project/centrifuge.json"

"$bin" check "$tmp/project" --cache "$tmp/cache" --format json --verbose > "$tmp/first.json" 2> "$tmp/first.err"
"$bin" check "$tmp/project" --cache "$tmp/cache" --format json --verbose > "$tmp/second.json" 2> "$tmp/second.err"
cmp "$tmp/first.json" "$tmp/second.json"
grep -Eq '0 hits, 1 misses' "$tmp/first.err"
grep -Eq '1 hits, 0 misses' "$tmp/second.err"
for entry in "$tmp/cache"/*.json; do printf 'corrupt\n' > "$entry"; done
"$bin" check "$tmp/project" --cache "$tmp/cache" --format json --verbose > "$tmp/recovered.json" 2> "$tmp/recovered.err"
cmp "$tmp/first.json" "$tmp/recovered.json"
grep -Eq '0 hits, 1 misses' "$tmp/recovered.err"

"$bin" audit "$tmp/project" --format json --baseline "$tmp/first.json" > "$tmp/unchanged.json"
grep -Eq '"health_delta":0' "$tmp/unchanged.json"
printf '%s\n' '{"no_new_cycles":true,"no_health_regression":true}' > "$tmp/project/centrifuge.json"
cat > "$tmp/project/cycle.blood" <<'SOURCE'
namespace sample.cycle
pub fn one() -> u64 { sample.other.two() }
SOURCE
cat > "$tmp/project/other.blood" <<'SOURCE'
namespace sample.other
pub fn two() -> u64 { sample.cycle.one() }
SOURCE
status=0
"$bin" audit "$tmp/project" --format json --baseline "$tmp/first.json" > "$tmp/regressed.json" 2> "$tmp/regressed.err" || status=$?
test "$status" -eq 1
grep -Eq 'new circular dependencies' "$tmp/regressed.err"
grep -Eq '"new_cycles":\[\["sample.cycle","sample.other"\]\]' "$tmp/regressed.json"

"$bin" check fixtures/clones --min-tokens 15 --format sarif > "$tmp/dupes.sarif"
grep -Eq '"version":"2.1.0"' "$tmp/dupes.sarif"
grep -Eq '"ruleId":"CF201"' "$tmp/dupes.sarif"

"$bin" check src --quiet > "$tmp/self.txt"
grep -Eq 'Frontend errors[[:space:]]+0$' "$tmp/self.txt"
printf '%s\n' 'Integration checks passed'
