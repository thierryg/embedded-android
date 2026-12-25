#!/bin/bash
# bootchart.sh - bootchart.py in bash and awk: summarize the files of /data/bootchart.
#
# usage: bootchart.sh DIRECTORY load [STEP]     CPU and disk use, one line per STEP seconds (0.5)
#        bootchart.sh DIRECTORY top [COUNT]     the processes that used the most CPU time (15)
export LC_ALL=C
case $2 in
load)
    # proc_diskstats.log is read first: read[date] and written[date] are sums over the disks.
    awk -v step="${3:-0.5}" '
        FNR == 1 { file++; start = 1 }
        NF == 0 { start = 1; next }
        start { date = $1; start = 0; next }
        file == 1 {
            if ($3 ~ /^(vd[a-z]|sd[a-z]|mmcblk[0-9]|nvme[0-9]n[0-9])$/) { rd[date] += $6; wr[date] += $10 }
            next
        }
        $1 != "cpu" { next }
        {
            now[1] = $2 + $3; now[2] = $4 + $7 + $8; now[3] = $6; now[4] = $5
            r = (date in rd) ? rd[date] : r; w = (date in wr) ? wr[date] : w
            if (first == "") {
                print "  time  user   sys iowait  idle  read MB/s  write MB/s"
                first = 1
            } else {
                if (date - last < step * 100) next
                total = 0
                for (i = 1; i <= 4; i++) total += now[i] - old[i]
                if (!total) total = 1
                line = sprintf("%6.2f", date / 100)
                for (i = 1; i <= 4; i++) line = line sprintf("%6.1f", 100 * (now[i] - old[i]) / total)
                k = 512 / 1000000 / ((date - last) / 100)
                printf "%s%11.1f%12.1f\n", line, (r - oldr) * k, (w - oldw) * k
            }
            for (i = 1; i <= 4; i++) old[i] = now[i]
            last = date; oldr = r; oldw = w
        }' "$1/proc_diskstats.log" "$1/proc_stat.log"
    ;;
top)
    echo "   cpu s  user   sys  start s    pid  process"
    awk '
        match($0, /\(.*\) /) {
            name = substr($0, RSTART + 1, RLENGTH - 3); split(substr($0, RSTART + RLENGTH), w, " ")
            key = $1 " " w[20]
            user[key] = w[12]; sys[key] = w[13]; names[key] = name
        }
        END {
            for (key in names) { split(key, k, " ")
                printf "%d %d %d %d %d %s\n", user[key] + sys[key], k[1], k[2], user[key], sys[key], names[key] }
        }' "$1/proc_ps.log" | sort -k1,1nr -k2,2n -k3,3n | head -n "${3:-15}" |
        awk '{ name = $0; sub(/^([^ ]+ ){5}/, "", name)
               printf "%8.2f%6.2f%6.2f%9.2f%7d  %s\n", $1 / 100, $4 / 100, $5 / 100, $3 / 100, $2, name }'
    ;;
*) sed -n '2,5s/^# \{0,1\}//p' "$0" >&2; exit 1 ;;
esac
