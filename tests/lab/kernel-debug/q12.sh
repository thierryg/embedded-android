#!/bin/bash
# q12.sh - read the sources of wakelocks, wakeup reasons, suspend service and CPU time accounting
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
H=$LAB/w/h; F=$H/ackdiff/files; A=$H/../aosp
echo "== wakelock.c"; grep -nE "^(static|int|ssize_t|struct)|__pm_stay|__pm_wakeup|LIMIT|wakeup_source" $H/common/kernel/power/wakelock.c | head -34
echo "== wakeup_reason"; grep -nE "^(static|void|int|bool)|sysfs|printk|pr_" $F/kernel/power/wakeup_reason.c | cut -c1-120 | head -40
echo "== susp"; ls $A/system/hardware/interfaces/suspend/aidl/default/ | tr '\n' ' '; grep -n "wakeup_count\|kSysPower" $A/system/hardware/interfaces/suspend/aidl/default/*.cpp | cut -c60-230 | head -14
ls $A/system/hardware/interfaces/suspend/bpf* 2>/dev/null; ls $A/system/hardware/interfaces/suspend $A/system/memory 2>/dev/null | tr '\n' ' '
echo "== uid_sys_stats"; grep -nE "proc_create|proc_mkdir|^static.*show|sanity" $F/drivers/misc/uid_sys_stats.c | cut -c1-120
echo "== cpufreq_times"; grep -nE "^(static|void|int)|proc" $F/drivers/cpufreq/cpufreq_times.c | cut -c1-110 | head -14; grep -rn "cpufreq_task_times_init\|time_in_state" $F/fs/proc/base.c $F/kernel/fork.c | head -4 | cut -c90-200
echo "== timeInState users"; ls $A/system/bpfprogs 2>/dev/null | tr '\n' ' '; grep -rln "uid_time_in_state\|timeInState" $A/frameworks/native/libs/cputimeinstate 2>/dev/null | head -3
