#!/system/bin/sh
# collect.sh - runs on the device as root: for the zygote and each of its children, one line
# "PID PPID NAME" that begins with "=", then /proc/PID/smaps_rollup.
zygote=$(getprop init.svc_debug_pid.zygote)
ps -A -o PID,PPID,NAME | while read -r pid ppid name; do
    [ "$pid" = "$zygote" ] || [ "$ppid" = "$zygote" ] || continue
    echo "= $pid $ppid $name"
    cat "/proc/$pid/smaps_rollup" 2>/dev/null
done
