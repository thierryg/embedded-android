#!/bin/bash
# svcmap.sh - who provides the services of a device? Reads the files of collect.sh.
#
# Usage: svcmap.sh summary MAP         processes, with the number of their services
#        svcmap.sh show MAP TEXT       services whose line contains TEXT
#        svcmap.sh diff MAP1 MAP2      what MAP2 removes (-), adds (+), and moves (*)
# svcmap.py does the same in Python.
set -euo pipefail
export LC_ALL=C # the same order as Python

usage() { sed -n '4,6s/^# //p' "$0" >&2; exit 2; }

# check FILE...: every line must have four fields.
check() { awk -F'|' 'NF != 4 { print "svcmap: bad line in " FILENAME ": " $0; exit 1 }' "$@" >&2; }

case "${1:-}:$#" in
summary:2)
    check "$2"
    awk -F'|' '{ n[$3]++ } END { for (p in n) printf "%5d %s\n", n[p], p }' "$2" | sort -k1,1nr -k2
    awk -F'|' '!n[$3]++ { p++ } END { printf "%5d services, %d processes\n", NR, p }' "$2"
    ;;
show:3)
    check "$2"
    sort -t'|' -k1,1 "$2" | text=$3 awk -F'|' 'index($0, ENVIRON["text"]) {
        printf "%s\n    interface %s\n    process   %s\n    type      %s\n",
               $1, $2 == "" ? "-" : $2, $3, $4 == "" ? "-" : $4 }'
    ;;
diff:3)
    check "$2" "$3"
    # [snippet:diff]
    awk -F'|' '
        NR == FNR { old[$1] = $3; next }
        !($1 in old) { print $1 "|+ " $1 " (" $3 ")" }
        $1 in old && old[$1] != $3 { print $1 "|* " $1 ": " old[$1] " -> " $3 }
        { delete old[$1] }
        END { for (name in old) print name "|- " name " (" old[name] ")" }' "$2" "$3" |
        sort -t'|' -k1,1 | cut -d'|' -f2- |
        awk '{ print } END { print NR " differences"; exit NR > 0 }'
    # [/snippet]
    ;;
*) usage ;;
esac
