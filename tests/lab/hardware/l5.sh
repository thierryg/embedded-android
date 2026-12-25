#!/system/bin/sh
# l5.sh - find the mount point of a leftover adopted volume and the processes that use it
nsenter -t 1 -m -- grep "254:18 " /proc/self/mountinfo | cut -c1-160
M=$(grep "254:18 " /proc/1/mountinfo | awk '$4 == "/" {print $5}' | head -1)
echo "point: $M"
nsenter -t 1 -m -- find "$M" -type f | head -5
pm list packages -f | grep -c /mnt/expand
for d in /proc/[0-9]*; do ls -l $d/fd $d/cwd 2>/dev/null | grep -q "/mnt/expand/" && echo "user: $(cat $d/comm)"; done
