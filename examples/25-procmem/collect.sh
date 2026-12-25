#!/system/bin/sh
# collect.sh - runs on the device as root: one line of text for each number we need.
#
#   system KEY VALUE                      from /proc/meminfo
#   process PID ADJ NAME                  oom_score_adj and command
#   PID KEY VALUE                         from /proc/PID/smaps_rollup
#
# Kernel threads have no memory of their own: their smaps_rollup is empty.
sed 's/^\([^:]*\): *\([0-9]*\).*/system \1 \2/' /proc/meminfo
for dir in /proc/[0-9]*; do
    pid=${dir#/proc/}
    rollup=$(grep -E '^(Rss|Pss|Private_Clean|Private_Dirty|Swap|SwapPss):' "$dir/smaps_rollup") || continue
    [ "$rollup" ] || continue
    read -r adj <"$dir/oom_score_adj"
    # The command line has zero bytes between the arguments; keep the first one, without its path.
    name=$(tr '\0' '\n' <"$dir/cmdline" | head -n 1)
    [ "$name" ] || read -r name <"$dir/comm"
    echo "process $pid $adj ${name##*/}" | tr -d '\r'
    echo "$rollup" | sed "s/^\([A-Za-z_]*\): *\([0-9]*\).*/$pid \1 \2/"
done 2>/dev/null
