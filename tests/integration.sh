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
"$bin" fixtures/clean --format json -o "$tmp/bare.json"
cmp "$tmp/report.json" "$tmp/bare.json"

"$bin" dupes fixtures/clones --min-tokens 15 > "$tmp/dupes.txt"
grep -Eq 'normalized, 19 tokens, 3 occurrences' "$tmp/dupes.txt"
"$bin" duplication fixtures/clones --min-tokens 15 --format human --output-file "$tmp/duplication.txt"
cmp "$tmp/dupes.txt" "$tmp/duplication.txt"
"$bin" fixtures/clones --min-tokens 15 > "$tmp/combined.txt"
grep -Fxq '── Dead Code ──' "$tmp/combined.txt"
grep -Fxq '── Duplication ──' "$tmp/combined.txt"
grep -Fxq '── Complexity ──' "$tmp/combined.txt"
grep -Fq '[medium CF201]' "$tmp/combined.txt"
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

git_project="$tmp/git project"
mkdir -p "$git_project/src"
cp fixtures/clones/*.blood "$git_project/src/"
cat > "$git_project/src/untouched.blood" <<'SOURCE'
namespace sample.untouched
priv fn unused() -> u64 { 1 }
SOURCE
printf '%s\n' 'ignored.blood' > "$git_project/.gitignore"
git -C "$git_project" init -q
git -C "$git_project" add .
git -C "$git_project" -c user.name=Centrifuge -c user.email=test@example.invalid commit -qm base
"$bin" audit "$git_project/src" --changed-since HEAD --fail-under 100 > "$tmp/no-changes.txt"
grep -Eq '^Changed Blood files +0$' "$tmp/no-changes.txt"
printf '\n// changed\n' >> "$git_project/src/third.blood"
git -C "$git_project" add src/third.blood
cp fixtures/clean/simple.blood "$git_project/src/new file.blood"
cp fixtures/clean/simple.blood "$git_project/src/ignored.blood"
"$bin" audit "$git_project/src/" --changed-since HEAD --min-tokens 15 > "$tmp/changed.txt"
grep -Eq '^Changed Blood files +2$' "$tmp/changed.txt"
grep -Eq 'third.blood:.*\[medium CF201\] 3 occurrences' "$tmp/changed.txt"
if grep -Fq '[low CF301]' "$tmp/changed.txt"; then
    printf '%s\n' 'Audit reported an unused function from an unchanged file' >&2
    exit 1
fi
"$bin" audit "$git_project/src/new file.blood" --changed-since HEAD --quiet > "$tmp/changed-file.txt"
grep -Eq '^Changed Blood files +1$' "$tmp/changed-file.txt"
"$bin" audit "$git_project/src" --changed-since HEAD --exclude third.blood --exclude 'new file.blood' > "$tmp/excluded-changes.txt"
grep -Eq '^Changed Blood files +0$' "$tmp/excluded-changes.txt"
status=0
"$bin" audit "$git_project/src" --changed-since no-such-ref > /dev/null 2> "$tmp/ref.err" || status=$?
test "$status" -eq 2
grep -Fq 'Git rev-parse failed' "$tmp/ref.err"
status=0
"$bin" check "$git_project/src" --changed-since HEAD > /dev/null 2> "$tmp/scope.err" || status=$?
test "$status" -eq 2
grep -Fq -- '--changed-since requires the audit command' "$tmp/scope.err"

"$bin" check src --quiet > "$tmp/self.txt"
grep -Eq 'Frontend errors[[:space:]]+0$' "$tmp/self.txt"
printf '%s\n' 'Integration checks passed'
