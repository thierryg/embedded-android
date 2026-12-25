#!/system/bin/sh
# adjwatch.sh PACKAGE SECONDS - runs on the device as root: print each change of the importance of
# a process, as the kernel sees it.
#
# Columns: time of the log, oom_score_adj, group of processors (cpuset), frozen (1) or not (0).
# The last one is read in the cgroup of the process, /sys/fs/cgroup/apps/uid_N/pid_M.
end=$(($(date +%s) + $2))
last='' pid=''
while [ "$(date +%s)" -lt $end ]; do
    if [ -z "$pid" ] || [ ! -d "/proc/$pid" ]; then
        pid=$(pidof "$1") || { sleep 0.1; continue; }
        group=/sys/fs/cgroup$(sed -n 's/^0:://p' "/proc/$pid/cgroup")
    fi
    read -r adj <"/proc/$pid/oom_score_adj" || continue
    read -r set <"/proc/$pid/cpuset"
    read -r frozen <"$group/cgroup.freeze"
    line="$(printf '%4d  %-18s %s' "$adj" "$set" "$frozen")"
    [ "$line" = "$last" ] || echo "$(date +%H:%M:%S.%3N)  $line"
    last=$line
    sleep 0.05
done 2>/dev/null
