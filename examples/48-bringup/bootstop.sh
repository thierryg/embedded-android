#!/bin/bash
# bootstop.sh - where did the start of Android stop, and which process prevents it from going on?
#
# Usage: adb logcat -d -b all | bootstop.sh        or: bootstop.sh LOG...
#
# Same report as bootstop.py: last milestone, restarts of the zygote, exceptions of the system
# server, native crashes, services for which somebody waited.
export LC_ALL=C
[ "$1" = -h ] || [ "$1" = --help ] && { sed -n '2,7s/^# \{0,1\}//p' "$0"; exit 1; }

diagnose() {
    awk '
    BEGIN {
        n = split("start|the zygote starts the virtual machine|preload_start|the zygote loads the classes|" \
            "preload_end|the zygote starts the system server|" \
            "system_run|first services: installd, activity, power, display|" \
            "pms_start|the package manager reads its settings|" \
            "pms_system_scan_start|packages of the system partitions|" \
            "pms_data_scan_start|packages of /data|pms_scan_end|permissions, dexopt state|" \
            "pms_ready|the other services: battery, window, input, network...|" \
            "ams_ready|SystemUI and the launcher start, first frame|" \
            "enable_screen|end: sys.boot_completed", part, "|")
        for (i = 1; i <= n; i += 2) { name[(i + 1) / 2] = "boot_progress_" part[i]; then[(i + 1) / 2] = part[i + 1] }
    }
    function short(s) { while (match(s, /^[A-Za-z0-9_]+\.[A-Za-z_]/)) s = substr(s, RLENGTH); return s }
    # print the entries of a table with the count first, for sort
    function dump(table, letter,   k) { for (k in table) if (table[k] > 0) printf "%s\t%d\t%s\n", letter, table[k], k }
    !/^[0-9][0-9]-[0-9][0-9] [0-9:.]+ +[0-9]+ +[0-9]+ [A-Z] / { next }
    {
        text = $0
        sub(/^[0-9][0-9]-[0-9][0-9] [0-9:.]+ +[0-9]+ +[0-9]+ [A-Z] /, "", text)
    }
    text ~ /^boot_progress_/ { split(text, p, ": "); if (!(p[1] in first)) first[p[1]] = p[2]; next }
    text ~ /^init    : Service .zygote. .*received/ { zygote++; next }
    text ~ /^AndroidRuntime: / {
        text = substr(text, 17)
        if (text ~ /^\*\*\* FATAL EXCEPTION IN SYSTEM PROCESS/) { state = 1; fatal = "" }
        else if (state == 1 && text !~ /^\tat/) { state = 2; fatal = short(text); java[fatal]++ }
        else if (state == 2 && text ~ /^Caused by: /) {
            java[fatal]--; sub(/  <- .*/, "", fatal)
            fatal = fatal "  <- " short(substr(text, 12)); java[fatal]++
        }
        next
    }
    text ~ /^DEBUG   : / {
        text = substr(text, 11)
        if (text ~ /^Cmdline: /) process = substr(text, 10)
        else if (process != "" && text ~ /^Abort message: /) {
            text = substr(text, 17); sub(/\047+$/, "", text); native[process ": " text]++; process = ""
        } else if (process != "" && text ~ / #00 /) {
            function_ = "?"
            if (match(text, /\(.*\+[0-9]+\)/)) { function_ = substr(text, RSTART + 1, RLENGTH - 2); sub(/\+[0-9]+$/, "", function_) }
            native[process ": in " function_]++; process = ""
        }
        next
    }
    text ~ /Waited one second for / { sub(/.*Waited one second for /, "", text); sub(/ \(.*/, "", text); waits[text]++ }
    END {
        for (i = n / 2; i > 0; i--) if (name[i] in first) break
        if (i) {
            printf "L\t0\t%s, %.1f s after the start of the kernel\n", name[i], first[name[i]] / 1000
            printf "T\t0\t%s\n", then[i]
        } else printf "L\t0\tnone: the zygote did not start, read the kernel log and init\n"
        printf "Z\t0\tkilled %d times\n", zygote
        dump(java, "J"); dump(native, "N"); dump(waits, "W")
    }' "$1" > "$tmp"
    awk -F'\t' '$1 == "L" { print "last milestone  " $3 } $1 == "T" { print "then            " $3 }
        $1 == "Z" { print "zygote          " $3 }' "$tmp"
    local letter title
    for title in "J:system server" "N:native crashes" "W:waits"; do
        letter=${title%%:*} title=${title#*:}
        grep "^$letter" "$tmp" | sort -t$'\t' -k2,2nr -k3 | head -n 3 | awk -F'\t' -v title="$title" '
            { printf "%-16s%d x %s\n", NR == 1 ? title : "", $2, substr($3, 1, 240) }
            END { if (!NR) printf "%-16snone\n", title }'
    done
}

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
[ $# -gt 0 ] || set -- -
for log; do
    [ $# -gt 1 ] && echo "== $log"
    diagnose "$log"
done
