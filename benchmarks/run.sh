#!/bin/sh
set -eu
if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
    printf '%s\n' 'Usage: benchmarks/run.sh BINARY BLOOD_SOURCE_TREE [JOBS]' >&2
    exit 2
fi
bin=$1
root=$2
jobs=${3:-4}
report=$(mktemp)
trap 'rm -f "$report"' EXIT HUP INT TERM
uname -sm

measure() {
    label=$1
    shift
    printf '\n%s (%s frontend workers)\n' "$label" "$jobs"
    /usr/bin/time -p "$bin" check "$@" --jobs "$jobs" --format json --output "$report"
    jq -c '.totals | {files, lines, code_lines, functions, parse_errors}' "$report"
}

measure 'Parser sources' "$root/compiler/syntax/parse"
measure 'Checker sources' "$root/compiler/check"
measure 'Compiler subset' "$root/compiler" --exclude drive --exclude llvm --exclude check --exclude emit
measure 'Full compiler' "$root/compiler"
