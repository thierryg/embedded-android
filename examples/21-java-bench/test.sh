#!/bin/bash
# test.sh - run the five loops in six ways and check the order of the results. PASSES=9 gives
# more stable numbers than the default of 3.
cd "$(dirname "$0")" && . ../lib.sh
need_device
dir=$T/javabench
sh_user "mkdir -p $dir"
for f in bin/javabench.apk bin/cbench bench.sh install-dm.sh profile.txt; do
    push $f
    sh_user "mv $T/$(basename $f) $dir/"
done
out=$(sh_user "sh $dir/bench.sh ${PASSES:-3}")

# the same package, installed with and without a baseline profile
state() { sh_user 'pm art dump org.example.bench' | grep -o '\[status=[a-z-]*\] \[reason=[a-z-]*\]'; }
sh_root "sh $dir/install-dm.sh $dir"
with=$(state)
sh_user 'pm uninstall org.example.bench' >/dev/null
sh_user "pm install $dir/javabench.apk" >/dev/null
without=$(state)
sh_user 'pm uninstall org.example.bench' >/dev/null
sh_root "rm -r $dir"

# median MODE LOOP [FIELD]: median of the passes, in us (field 3: first round, 4: median)
median() {
    awk -v m="$1" -v l="$2" -v f="${3:-4}" '$1 == m && $2 == l { print $f }' <<<"$out" |
        sort -n | awk '{ v[NR] = $1 } END { print v[int((NR + 1) / 2)] }'
}
modes=(cpp aot+jit aot jit nterp switch)
loops=(arith sieve matrix calls objects)
printf '%-10s' "us"; printf '%9s' "${modes[@]}" "jit first"; echo
for l in "${loops[@]}"; do
    printf '%-10s' "$l"
    for m in "${modes[@]}"; do printf '%9d' "$(median "$m" "$l")"; done
    printf '%9d\n' "$(median jit "$l" 3)"
done
for l in "${loops[@]}"; do
    expect "$l: Java and C++ give the same result" "^1$" \
        "$(awk -v l=$l '$2 == l { print $5 }' <<<"$out" | sort -u | wc -l)"
done
for l in arith calls; do
    [ "$(median aot $l)" -lt "$(median nterp $l)" ] && ok "$l: compiled code is faster than nterp" || ko $l
    [ "$(median nterp $l)" -lt "$(median switch $l)" ] && ok "$l: nterp is faster than the switch" || ko $l
done
expect "with a profile, the methods are compiled at installation" "speed-profile.*install-dm" "$with"
expect "without a profile, the code is only verified" "status=verify.*reason=install\]" "$without"
finish
