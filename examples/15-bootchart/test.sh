#!/bin/bash
# test.sh - compare both versions of the analyzer on the recorded boot of sample/.
cd "$(dirname "$0")" && . ../lib.sh
while read -r request; do
    # shellcheck disable=SC2086  # the request is a list of words
    cmp -s <(python3 bootchart.py sample $request) <(./bootchart.sh sample $request) &&
        ok "$request: same output in Python and bash" || ko "$request: outputs differ"
done <<'EOF'
load 0.5
load 1
top 5
top 40
EOF
out=$(python3 bootchart.py sample top 5)
echo "$out"
expect "system_server is the first consumer of CPU time" "system_server" "$(sed -n 2p <<<"$out")"
finish
