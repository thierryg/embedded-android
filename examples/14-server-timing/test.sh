#!/bin/bash
# test.sh - compare both versions of the analyzer on the recorded boot of sample.txt.
cd "$(dirname "$0")" && . ../lib.sh
for count in 5 15 100; do
    cmp -s <(python3 server_timing.py sample.txt $count) <(./server_timing.sh sample.txt $count) &&
        ok "$count steps: same output in Python and bash" || ko "$count steps: outputs differ"
done
out=$(python3 server_timing.py sample.txt 15)
echo "$out"
expect "a step whose start is lost is marked" "[0-9]+\? +2990 +[0-9.]+ +M StartServices" "$out"
expect "work of the other threads is seen" " A SystemUserUnlock" "$out"
finish
