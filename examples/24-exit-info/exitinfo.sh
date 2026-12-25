#!/bin/bash
# exitinfo.sh [-l] [FILE] - why did the processes of the applications end?
#
# FILE is the output of "dumpsys activity exit-info" (default: standard input).
#   default  number of ends for each reason, and the packages concerned
#   -l       one line per end, the most recent first: time, process, importance, memory, reason
# Same output as exitinfo.py.
set -euo pipefail
export LC_ALL=C
list=
if [ "${1:-}" = -l ]; then list=1; shift; fi
# One line per end, with tabs: time, pid, process, importance, rss, reason.
awk '
/^ +timestamp=/ {
    time = $1 " " $2; sub(/^timestamp=/, "", time); sub(/\..*/, "", time)
    pid = $3; sub(/^pid=/, "", pid); process = ""
}
/ reason=[0-9]+ \(/ {
    process = $1; sub(/^process=/, "", process)
    reason = $0; sub(/.* reason=[0-9]+ \(/, "", reason); sub(/\) subreason=.*/, "", reason)
    detail = $0; sub(/.* subreason=[0-9]+ \(/, "", detail); sub(/\) status=.*/, "", detail)
    if (detail != "UNKNOWN") reason = reason " (" detail ")"
}
/^ +importance=/ && process != "" {
    split($1, i, "="); split($3, r, "=")
    print time "\t" pid "\t" process "\t" i[2] "\t" r[2] "\t" reason
    process = ""
}' "$@" |
if [ "$list" ]; then
    sort -t $'\t' -k1,1r -k2,2nr |
        awk -F '\t' '{ printf "%s  %-36s %4s %7s  %s\n", $1, $3, $4, $5, $6 }'
else
    sort -t $'\t' -k6,6 -k3,3 | awk -F '\t' '
        function flush() { if (n) printf "%4d  %s:%s\n", n, reason, names }
        { sub(/:.*/, "", $3) }
        $6 != reason { flush(); reason = $6; n = 0; names = ""; kinds = 0; last = "" }
        { n++; total++ }
        $3 != last { last = $3; if (kinds++ < 4) names = names " " $3 }
        END { flush(); printf "%4d  ends\n", total }' |
        awk '$2 == "ends" { end = $0; next } { print } END { print end }' |
        sort -s -k1,1nr -k2 | awk '$2 == "ends" && NF == 2 { end = $0; next } { print } END { print end }'
fi
