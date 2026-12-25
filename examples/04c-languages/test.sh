#!/bin/bash
# test.sh - install the application, start it, and check that all languages agree.
cd "$(dirname "$0")" && . ../lib.sh
apk=bin/polyglot.apk
align=$(LD_LIBRARY_PATH=$AA_WORK/tools/lib64 "$AA_WORK/tools/bin/zipalign" -c -v -P 16 4 $apk | grep 'lib/')
expect "the libraries are on boundaries of 16 KB in the package" "OK" "$align"
grep -q BAD <<<"$align" && ko "badly aligned: $align"
for so in $(unzip -Z1 $apk 'lib/*'); do
    unzip -p $apk "$so" > "$AA_WORK/build/polyglot/t/one.so"
    "$AA_WORK"/tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-readelf -lW "$AA_WORK/build/polyglot/t/one.so" |
        awk '$1 == "LOAD" && strtonum($NF) < 16384 { bad = 1 } END { exit bad }' || ko "$so: segments aligned on 4 KB"
done
ok "the segments of all the libraries are aligned on 16 KB"

need_device
# The shell is not in the application: the same calculation with a smaller limit, against Python.
expect "the shell of Android agrees with Python" "^$(cd lang && python3 -Bc 'import longest; print(longest.longest(3000))')\$" \
    "$(push lang/longest.sh; sh_user "sh $T/longest.sh 3000; rm $T/longest.sh")"
install_apk $apk >/dev/null
expect "the activity starts" "Status: ok" "$(sh_user 'am start -W -n org.example.polyglot/.MainActivity')"
pid=$(sh_user 'pidof org.example.polyglot')
for _ in $(seq 60); do
    out=$(sh_user "logcat -d -v raw --pid=$pid -s polyglot:I" | grep -v -E '^(type=|---)')
    grep -q '^done' <<<"$out" && break
    sleep 1
done
echo "$out"
expect "the application ran to the end" "^done" "$out"
results=$(grep -oE '[0-9]+ \([0-9]+\)' <<<"$out" | sort | uniq -c)
expect "all languages give the same result" '^ *[0-9]+ 26623 \(307\)$' "$results"
grep -E "failed" <<<"$out" && ko "a language failed" || ok "no language failed"
# best NAME: the best time in microseconds
best() { awk -v n="$1" 'index($0, n " ") == 1 { print int($(NF - 1) * 1000) }' <<<"$out"; }
[ "$(best C)" -lt "$(best Lua)" ] && ok "C is faster than the interpreter of Lua" || ko "C is not faster than Lua"
sh_user "am force-stop org.example.polyglot; pm uninstall org.example.polyglot; rm -f $T/polyglot.apk" >/dev/null
finish
