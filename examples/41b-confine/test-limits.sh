#!/bin/bash
# test-limits.sh - install limits.rc on the second virtual device, and check that init applies
# the limits and that the kernel kills the service that leaks.
#
# About four minutes: installing a file in /system needs "adb remount" and two restarts.
# "make check" does not run it. The first device is not touched.
cd "$(dirname "$0")" && . ../lib.sh
[ -z "${AA_ADB:-}" ] || { echo "41b-confine limits: SKIP, only on Cuttlefish"; exit 0; }
export CVD_NUM=2 CVD_MEM=${CVD_MEM:-3072} CVD_CPUS=${CVD_CPUS:-3}
CVD=../cuttlefish/cvd.sh
exec 9>"$AA_WORK/cvd2.lock"
flock 9 # one user of the second device at a time

# booted: wait until Android has started again
booted() {
    until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do
        "$CVD" adb connect 127.0.0.1:6521 >/dev/null 2>&1
        sleep 1
    done
}
# as_root: adbd restarts as root, which "adb remount" requires
as_root() { adb root >/dev/null; sleep 2; "$CVD" adb connect 127.0.0.1:6521 >/dev/null; }

"$CVD" start || exit 1
trap '"$CVD" stop >/dev/null' EXIT
as_root
adb remount -R 2>&1 | tail -1
sleep 5; booted
as_root
adb remount 2>&1 | tail -1
push limits.rc
sh_root "cp $T/limits.rc /system/etc/init/limits.rc; chmod 644 /system/etc/init/limits.rc
         restorecon /system/etc/init/limits.rc"
adb reboot; sleep 5; booted

# init refuses a service with memcg.limit_in_bytes, until a property allows the memory groups.
# A property "ro." can be set once: on a product, it belongs to the build.prop of a partition.
expect "without the property, init tries again and again" "restarting" "[$(sh_root getprop init.svc.opal_leak)]"
log=$(sh_root "dmesg | grep -E 'service memory controls|opal_leak'" | tail -8)
echo "$log" | cut -c1-170
expect "the reason is in the log of the kernel" "without per-process memory cgroup support" "$log"
expect "the limit of a UID needs no property" 67108864 \
    "$(sh_root 'cat /sys/fs/cgroup/system/uid_2951/memory.max; getprop init.svc.opal_small')"
sh_root "setprop ro.config.per_app_memcg true; setprop debug.opal.leak_killed 0; stop opal_leak; start opal_leak"
sleep 1
state=$(sh_root 'p=$(getprop init.svc_debug_pid.opal_leak); g=/sys/fs/cgroup/system/uid_2950/pid_$p
    echo "memory.max $(cat $g/memory.max)"
    echo "oom_score_adj $(cat /proc/$p/oom_score_adj)"
    grep -E "^(Uid|CapEff|CapBnd)" /proc/$p/status
    grep -E "processes|open files" /proc/$p/limits
    cat /proc/$p/cgroup
    echo "mnt $(readlink /proc/$p/ns/mnt) init $(readlink /proc/1/ns/mnt)"')
echo "$state"
expect "memory.max is the value of the .rc file" "memory.max 67108864" "$state"
expect "the service can be a victim of the OOM killer" "oom_score_adj -800" "$state"
expect "a user of its own" "Uid:.2950" "$state"
expect "no capability" "CapBnd:.0000000000000000" "$state"
expect "64 processes" "Max processes +64 +64" "$state"
expect "the cpuset of the profile" "cpuset:/system-background" "$state"
expect "the disk group of the profile" "blkio:/background" "$state"
mnt=$(sed -n 's/^mnt \(.*\) init \(.*\)/\1 \2/p' <<<"$state")
[ "${mnt% *}" != "${mnt#* }" ] && ok "a mount namespace of its own" || ko "mount namespace of init"
for ((i = 0; i < 60; i++)); do
    [ "$(sh_root getprop debug.opal.leak_killed)" = 1 ] && break
    sleep 1
done
expect "init has seen the death of the service" 1 "$(sh_root getprop debug.opal.leak_killed)"
log=$(sh_root "dmesg | grep -m1 'Memory cgroup out of memory: Killed'; dmesg | grep -E 'opal_leak.*(status|signal)' | tail -1")
echo "$log" | cut -c1-150
expect "killed by the limit of its group" "Memory cgroup out of memory.*tail" "$log"
expect "init reports it: 137 is 128 + 9, SIGKILL" "opal_leak.*(status 137|signal 9)" "$log"
finish
