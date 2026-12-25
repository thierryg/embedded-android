#!/bin/bash
# cow.sh [-n LINES] - what the children of the zygote still share with it.
#
# Reads the output of collect.sh on standard input. For each process, in kB:
#   rss      pages present in memory
#   pss      the same, each page divided by the number of processes that map it
#   file     clean shared pages: code and data of files, shared with every user of the file
#   zygote   dirty shared pages: written by the zygote before the fork, copied by nobody yet
#   private  pages that belong to this process only
# The last lines compare the sums. Same options and same output as cow.py.
set -euo pipefail
limit=1000000
if [ "${1:-}" = -n ]; then limit=$2; fi

# One line for each process: pid, five values, name.
table=$(awk '
    # prints the process that has just been read
    function flush() { if (v["Rss:"]) print pid, v["Rss:"], v["Pss:"], v["Shared_Clean:"],
        v["Shared_Dirty:"], v["Private_Clean:"] + v["Private_Dirty:"], name; split("", v) }
    $1 == "=" { flush(); pid = $2; name = $4; next }
    NF == 3 && $3 == "kB" { v[$1] = $2 }
    END { flush() }')
zygote=$(head -1 <<<"$table")
children=$(tail -n +2 <<<"$table" | sort -k2,2nr -k1,1n)
printf '%6s %8s %8s %8s %8s %8s  %s\n' pid rss pss file zygote private name
{ echo "$zygote"; awk -v n="$limit" 'NR <= n' <<<"$children"; } |
    while read -r row; do printf '%6s %8s %8s %8s %8s %8s  %s\n' $row; done
awk -v own="$(awk '{ print $5 }' <<<"$zygote")" '
    { n++; rss += $2; pss += $3; dirty += $5 }
    END {
        printf "%d children: sum of rss %d MB, sum of pss %d MB\n", n, rss / 1024, pss / 1024
        printf "pages of the zygote: %d MB seen by the children, %d MB in memory\n",
               dirty / 1024, own / 1024
    }' <<<"$children"
