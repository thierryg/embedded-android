#!/bin/bash
# test.sh - both versions agree on each type, and with abx2xml on real files.
cd "$(dirname "$0")" && . ../lib.sh
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT
./abxread.py types.abx >"$tmp/py"
./abxread.sh types.abx >"$tmp/sh"
cmp -s "$tmp/py" "$tmp/sh" && ok "all types: same output" || ko "all types: the outputs differ"
expect "64 bits" 'k21="-9223372036854775808"' "$(cat "$tmp/sh")"
need_device
for f in /data/system/packages.xml /data/system/users/0/settings_global.xml \
    /data/misc_de/0/apexdata/com.android.permission/access.abx; do
    # The file can change between two commands: copy it once on the device.
    sh_root "cp $f $T/state.abx; chmod 644 $T/state.abx; abx2xml $T/state.abx -" >"$tmp/ref"
    adb exec-out cat $T/state.abx >"$tmp/abx"
    sh_root "rm $T/state.abx"
    ./abxread.py "$tmp/abx" >"$tmp/py"
    ./abxread.sh "$tmp/abx" >"$tmp/sh"
    cmp -s "$tmp/py" "$tmp/sh" && ok "$(basename $f): same output" || ko "$(basename $f): Python and bash differ"
    # abx2xml writes no end of line at the end; the shell removes ours.
    [ "$(tr -d '\r' <"$tmp/ref")" = "$(cat "$tmp/py")" ] &&
        ok "$(basename $f): identical to abx2xml, $(stat -c %s "$tmp/abx") bytes" ||
        ko "$(basename $f): differs from abx2xml"
done
finish
