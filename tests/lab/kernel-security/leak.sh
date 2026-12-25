#!/bin/bash
# leak.sh - check that a cgroup memory limit kills a process that allocates without end
g=/sys/fs/cgroup/system/opal_leak
mkdir $g || exit 1
echo 67108864 > $g/memory.max; echo 0 > $g/memory.swap.max
sh -c "echo -800 > /proc/self/oom_score_adj; echo 0 > $g/cgroup.procs; cat /dev/zero | timeout 20 tail"
echo "exit $?"
grep -E "^(max|oom|oom_kill) " $g/memory.events
sleep 1; rmdir $g; ls /sys/fs/cgroup/system | grep opal
dmesg | grep -E "Memory cgroup out of memory" | tail -1 | cut -c1-170
