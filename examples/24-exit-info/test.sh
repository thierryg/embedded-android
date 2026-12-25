#!/bin/bash
# test.sh - both versions agree, on the sample and on the records of the device.
cd "$(dirname "$0")" && . ../lib.sh
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT
# same NAME FILE: both versions, both modes
same() {
    local mode
    for mode in "" -l; do
        ./exitinfo.py $mode "$2" >"$tmp/py"
        ./exitinfo.sh $mode "$2" >"$tmp/sh"
        cmp -s "$tmp/py" "$tmp/sh" && ok "$1: same output ${mode:-summary}" || ko "$1: outputs differ ${mode:-summary}"
    done
}
same sample sample.txt
expect "a reason with parentheses" "APP CRASH\(EXCEPTION\): org.example.journal" "$(./exitinfo.py sample.txt)"
expect "3 ends" "^ +3  ends$" "$(./exitinfo.sh sample.txt | tail -1)"
need_device
sh_root "dumpsys activity exit-info" >"$tmp/real"
same device "$tmp/real"
./exitinfo.py "$tmp/real"
finish
