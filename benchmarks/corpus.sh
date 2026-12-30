#!/bin/sh
set -eu

if [ "$#" -ne 3 ]; then
    printf '%s\n' 'Usage: benchmarks/corpus.sh BINARY CHECKOUT_DIRECTORY OUTPUT_DIRECTORY' >&2
    exit 2
fi
bin=$1
checkouts=$2
output=$3
manifest=$(dirname "$0")/corpus.tsv
mkdir -p "$output"

while IFS="$(printf '\t')" read -r name repository commit; do
    checkout="$checkouts/$name"
    if [ "$(git -C "$checkout" rev-parse HEAD)" != "$commit" ] ||
        [ -n "$(git -C "$checkout" status --porcelain)" ]; then
        printf '%s requires a clean checkout of %s at %s\n' "$name" "$repository" "$commit" >&2
        exit 2
    fi
    /usr/bin/time -p "$bin" check "$checkout" --jobs 4 --format json \
        --output "$output/$name.json" 2>"$output/$name.time"
    elapsed=$(awk '$1=="real" {print $2}' "$output/$name.time")
    jq -c --arg name "$name" --arg commit "$commit" --argjson seconds "$elapsed" \
        '{name:$name, commit:$commit, seconds:$seconds} + (.totals | {files,lines,code_lines,functions,parse_errors,duplication_percent}) + {health:.health.overall,cycles:(.architecture.cycles|length)}' \
        "$output/$name.json"
done < "$manifest"
