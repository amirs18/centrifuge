#!/bin/sh
set -eu

root=$(git rev-parse --show-toplevel)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

cd "$scratch"
mkdir src
cat > package.blood <<'MANIFEST'
Package { name: "demo", src: "src", entry: "demo.main", caps: [] }
MANIFEST
cat > src/main.blood <<'BLOOD'
namespace demo

pub fn main() -> u8 {
    let file = centrifuge.frontend.parse("sample.blood",
        "namespace demo\npub fn twice(n: u64) -> u64 { n + n }")
    let report = centrifuge.analysis.run([file], "check", 30, "info")
    if report.totals.functions == 1 && report.totals.parse_errors == 0 { 0 } else { 1 }
}
BLOOD

if [ "$#" -gt 0 ]; then
    blood pkg add "$@"
else
    blood pkg add "file://$root" --path src --name centrifuge --rev "$(git -C "$root" rev-parse HEAD)"
fi
blood check
blood run
