#!/bin/bash
# test.sh - verify the statistics on recorded measurements, then measure two rounds.
cd "$(dirname "$0")" && . ../lib.sh

a=$(./stats.py data/wait60.txt)
echo "$a"
expect "an effect of 150 ms is found in 54 rounds" \
    "without - with-wait: -170 .* a real difference" "$a"
expect "it is not found in 16 rounds" "no conclusion" "$(./stats.py data/wait.txt)"
expect "two identical variants do not differ" "speed-again - verify: .* no conclusion" \
    "$(./stats.py data/filters.txt)"
for file in data/*.txt; do
    expect "$(basename "$file"): same page with bash" "^$" \
        "$(./stats.sh "$file" | diff - <(./stats.py "$file"))"
done

need_device
expect "install the application" Success "$(install_apk bin/opaltrace.apk)"
a=$(./coldstart.sh -n 2 org.example.opal.trace/.SlowActivity \
    'with-wait=settings put global opal_wait_ms 150' \
    'without=settings put global opal_wait_ms 0')
echo "$a"
expect "a cold start is measured" "^[12] with-wait [0-9]+$" "$a"
expect "both programs read it" "^$" "$(./stats.sh <<<"$a" | diff - <(./stats.py <<<"$a"))"
sh_user "settings delete global opal_wait_ms; pm uninstall org.example.opal.trace
    rm -f $T/opaltrace.apk" >/dev/null
finish
