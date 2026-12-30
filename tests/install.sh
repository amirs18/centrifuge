#!/bin/sh
set -eu

root=$(git rev-parse --show-toplevel)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cd "$scratch"

sh "$root/scripts/install.sh" "bin with spaces"
test ! -e package.blood
test ! -e package.lock
PATH="$scratch/bin with spaces" centrifuge --version | grep -Fx 'centrifuge 0.1.5'
