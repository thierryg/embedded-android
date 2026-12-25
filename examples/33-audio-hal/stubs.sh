#!/bin/bash
# stubs.sh - compile the generated C++ files, four at a time.
#
# Usage: stubs.sh DIRECTORY COMPILER [OPTION...]
set -euo pipefail
dir=$1
shift
jobs=()
# finish: wait for the running compilers, stop if one of them failed
finish() { for j in "${jobs[@]}"; do wait "$j" || exit 1; done; jobs=(); }
while read -r file; do
    "$@" -c "$file" -o "${file%.cpp}.o" &
    jobs+=($!)
    [ ${#jobs[@]} -lt 4 ] || finish
done < <(find "$dir/gen" -name '*.cpp')
finish
