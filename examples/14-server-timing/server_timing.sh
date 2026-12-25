#!/bin/bash
# server_timing.sh - server_timing.py in bash and awk: where does system_server spend its time?
#
# usage: server_timing.sh LOG [COUNT]      LOG is the output of "logcat -d -v monotonic,uid"
#    own ms ("?": start of the step not in the log), total ms, date of the end in seconds,
#    M (main thread) or A (another one), name
export LC_ALL=C
[ $# -ge 1 ] || { sed -n '2,6s/^# \{0,1\}//p' "$0" >&2; exit 1; }
echo " own ms  total ms    end s    step"
awk '
    # stack[t, i] and inner[t, i]: names of the open steps of the thread t, time of their children
    $6 !~ /^SystemServerTiming(Async)?:$/ || $5 !~ /^[DV]$/ { next }
    {
        t = $3 " " $4; text = $0; sub(/^.*SystemServerTiming(Async)?: /, "", text)
        if (!match(text, / took to complete: [0-9]+ms$/)) {
            n = ++depth[t]; stack[t, n] = text; inner[t, n] = 0; next
        }
        name = substr(text, 1, RSTART - 1); total = substr(text, RSTART + 19) + 0
        for (i = depth[t]; i > 0 && stack[t, i] != name; i--);
        children = 0; mark = "?"
        if (i > 0) { children = inner[t, i]; depth[t] = i - 1; mark = " " }
        if (depth[t] > 0) inner[t, depth[t]] += total
        own = total - children; if (own < 0) own = 0
        printf "%d\t%d\t%s\t%s\t%s\t%s\n", own, total, $1, ($3 == $4 ? "M" : "A"), name, mark
    }' "$1" | sort -t "$(printf '\t')" -k1,1nr -k2,2nr -k3,3n -k5,5 | head -n "${2:-15}" |
    awk -F'\t' '{ printf "%7d%s %8d %8s  %s %s\n", $1, $6, $2, $3, $4, $5 }'
