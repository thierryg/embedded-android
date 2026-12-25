#!/bin/bash
# procmem.sh [-n COUNT] FILE - who uses the memory? FILE is the output of collect.sh.
#
# First table: the processes with the largest PSS (default: 12), in megabytes.
# Second table: the sums for each class of importance. The sum of the PSS is the real cost of the
# processes; the sum of the RSS counts the shared pages several times.
# Same output as procmem.py.
set -euo pipefail
export LC_ALL=C
count=12
if [ "${1:-}" = -n ]; then count=$2; shift 2; fi
file=${1:?usage: procmem.sh [-n COUNT] FILE}

# One line per process: pid, adj, RSS, PSS, USS, SwapPss, name.
table=$(awk '
$1 == "process" { pids[++n] = $2; adj[$2] = $3; name = $0; sub(/^process [0-9]+ -?[0-9]+ /, "", name)
                  sub(/ +$/, "", name); names[$2] = name; next }
$1 == "system"  { next }
{ value[$1, $2] = $3 }
END {
    for (i = 1; i <= n; i++) {
        p = pids[i]
        print p, adj[p], value[p, "Rss"], value[p, "Pss"],
              value[p, "Private_Clean"] + value[p, "Private_Dirty"], value[p, "SwapPss"], names[p]
    }
}' "$file")

# mb(kilobytes): megabytes with one decimal, in integer arithmetic.
mb='function mb(k,  t) { t = int((k * 10 + 512) / 1024); return int(t / 10) "." t % 10 }'

printf '%6s %5s %7s %7s %7s %7s  %s\n' PID ADJ RSS PSS USS SWAP NAME
sort -k4,4nr -k1,1n <<<"$table" | awk -v n="$count" "$mb"' NR <= n {
    name = $0; sub(/^([^ ]+ ){6}/, "", name)
    printf "%6s %5s %7s %7s %7s %7s  %s\n", $1, $2, mb($3), mb($4), mb($5), mb($6), name }'
echo
awk "$mb"'
function add(c) { count[c]++; rss[c] += $3; pss[c] += $4; uss[c] += $5; swap[c] += $6 }
BEGIN {
    n = split("-1000 -900 -700 99 200 899 1001", limit, " ")
    split("native;system;persistent;foreground;visible, perceptible;service, home, previous;cached", class, ";")
    printf "%-24s %5s %8s %8s %8s %8s\n", "CLASS", "COUNT", "RSS", "PSS", "USS", "SWAP"
}
{ for (i = 1; $2 > limit[i]; i++); add(class[i]); add("total") }
END {
    class[++n] = "total"
    for (i = 1; i <= n; i++) {
        c = class[i]
        if (count[c]) printf "%-24s %5d %8s %8s %8s %8s\n", c, count[c], mb(rss[c]), mb(pss[c]), mb(uss[c]), mb(swap[c])
    }
}' <<<"$table"
awk "$mb"' $1 == "system" { s[$2] = $3 }
END { printf "\nMemTotal %s, MemAvailable %s, swap used %s\n", mb(s["MemTotal"]), mb(s["MemAvailable"]),
             mb(s["SwapTotal"] - s["SwapFree"]) }' "$file"
