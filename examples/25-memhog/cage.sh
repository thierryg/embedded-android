#!/system/bin/sh
# cage.sh MAX SWAPMAX COMMAND... - runs on the device as root: run a command in its own memory
# cgroup, so that it can only harm itself, then print what happened.
#
# MAX and SWAPMAX have the format of the cgroup files: a number, 64M, or max.
cage=/sys/fs/cgroup/cage
mkdir $cage || exit 1
echo "$1" >$cage/memory.max
echo "$2" >$cage/memory.swap.max
shift 2
# A child shell enters the group, then becomes the command. The shell of adb has the value -1000,
# "never kill": with it, a program over its limit would not die, it would loop in the kernel.
sh -c 'echo 0 >/proc/self/oom_score_adj; echo $$ >'$cage'/cgroup.procs; exec "$@"' sh "$@"
echo "exit code $?"
echo "peak $(cat $cage/memory.peak), swap peak $(cat $cage/memory.swap.peak)"
grep -E "^(max|oom|oom_kill) " $cage/memory.events
rmdir $cage
