#!/bin/sh
set -eu

root=$(git rev-parse --show-toplevel)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cd "$scratch"

mkdir src
cat > package.blood <<'MANIFEST'
Package { name: "demo", src: "src", entry: "demo.main", caps: [.Fs, .Env, .Process, .Stdio, .Scheduler] }
MANIFEST
cat > src/main.blood <<'BLOOD'
namespace demo
pub fn main() -> u8 {
    let value: u8 = 2
    if value > 1 {
        return 0
    }
    1
}
BLOOD

if [ "$#" -eq 0 ]; then
    set -- "file://$root" --rev "$(git -C "$root" rev-parse HEAD)"
    # The CLI's sibling dependency resolves to the same local fixture repository.
    export BLOOD_PKG_ALLOW_LOCAL=1
fi
blood pkg add "$@" --path cmd --name centrifuge_cli --caps Fs,Env,Process,Stdio,Scheduler
runner=$(blood pkg info centrifuge_cli --format=tty | sed -n 's/^  cached: //p')/bin/centrifuge
mkdir no-jq
printf '#!/bin/sh\nprintf "jq must not be used by the package runner\\n" >&2\nexit 99\n' > no-jq/jq
chmod +x no-jq/jq
export PATH="$scratch/no-jq:$PATH"
test -f "$runner"
cp package.blood manifest.before
cp package.lock lock.before
sh "$runner" --version | grep -Fx 'centrifuge 0.1.7'
sh "$runner" health src --jobs 2 --format json --output report.json
grep -Fq '"parse_errors":0' report.json
grep -Fq '"path":"src/main.blood"' report.json
result=0
sh "$runner" audit src --fail-under 100 > gate.txt || result=$?
test "$result" -eq 1
cmp manifest.before package.blood
cmp lock.before package.lock
test "$(find src -type f | wc -l | tr -d ' ')" -eq 1

sh "$runner" --install-to "bin with spaces"
mkdir outside-project
(
    cd outside-project
    PATH="$scratch/bin with spaces" centrifuge --version
) | grep -Fx 'centrifuge 0.1.7'
cmp manifest.before package.blood
cmp lock.before package.lock
