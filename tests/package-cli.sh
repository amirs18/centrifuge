#!/bin/sh
set -eu

root=$(git rev-parse --show-toplevel)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cd "$scratch"

mkdir src
cat > package.blood <<'MANIFEST'
Package { name: "demo", src: "src", entry: "demo.main", caps: [.Fs, .Env, .Stdio, .Scheduler] }
MANIFEST
cat > src/main.blood <<'BLOOD'
namespace demo
pub fn main() -> u8 { 0 }
BLOOD
cp "$root/app/main.blood" src/centrifuge.blood

if [ "$#" -eq 0 ]; then
    set -- "file://$root" --rev "$(git -C "$root" rev-parse HEAD)"
    # The CLI's sibling dependency resolves to the same local fixture repository.
    export BLOOD_PKG_ALLOW_LOCAL=1
fi
blood pkg add "$@" --path cmd --name centrifuge_cli --caps Fs,Env,Stdio,Scheduler
blood run centrifuge_app.main -- --version | grep -Fx 'centrifuge 0.1.2'
blood run centrifuge_app.main -- health src --jobs 2 > report.txt
grep -Eq 'Frontend errors[[:space:]]+0$' report.txt
