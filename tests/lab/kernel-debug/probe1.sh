#!/bin/bash
# probe1.sh - on the device, as root: DMA-BUF, wakelocks, PSI, scheduler, freezer, BPF, LSM.
# Used by: ch. 45b, outputs of the device.
s=$(pidof system_server); echo "SS $s"
ls /proc/$s | tr "\n" " "; echo
cat /proc/$s/dmabuf_rss /proc/$s/dmabuf_pss /proc/$s/dmabuf_rss_hwm 2>&1 | tr "\n" " "; echo
echo "--pm"; ls /sys/power; cat /sys/power/wake_lock; cat /sys/power/autosleep 2>&1; ls /sys/kernel/wakeup_reasons; cat /sys/kernel/wakeup_reasons/last_resume_reason /sys/kernel/wakeup_reasons/last_suspend_time
ls /sys/class/wakeup | head -4 | tr "\n" " "; ls /sys/class/wakeup | wc -l; for f in /sys/class/wakeup/wakeup0/*; do [ -f $f ] && echo "$(basename $f)=$(cat $f 2>/dev/null | head -1)"; done | tr "\n" " "; echo
echo "--uid"; ls /proc/uid* /proc/uid_*; head -3 /proc/uid_cputime/show_uid_stat; cat /proc/uid_time_in_state | head -3 | cut -c1-120
echo "--mm"; cat /sys/kernel/mm/lru_gen/enabled /sys/kernel/mm/lru_gen/min_ttl_ms; ls /sys/kernel/mm; cat /sys/block/zram0/comp_algorithm /sys/block/zram0/disksize /sys/block/zram0/mm_stat; cat /proc/pressure/memory; grep -E "Gcma|Cma|FileHuge|ION|Zram|Swap" /proc/meminfo; ls /sys/block/zram0 | tr "\n" " "
echo "--sched"; cat /sys/kernel/sched_ext/state; ls /sys/devices/system/cpu/cpufreq/ 2>&1; cat /proc/cgroups | cut -f1 | tr "\n" " "; mount | grep cgroup; ls /dev/cpuset /dev/cpuctl /sys/fs/cgroup 2>&1 | head -60 | tr "\n" " "
cat /proc/sys/kernel/sched_util_clamp_min_rt_default /proc/sys/kernel/perf_event_paranoid /proc/sys/kernel/kptr_restrict /proc/sys/kernel/dmesg_restrict /proc/sys/kernel/randomize_va_space /proc/sys/kernel/unprivileged_bpf_disabled
echo "--sec"; cat /proc/$s/status | grep -E "Seccomp|NoNewPrivs|CapEff"; cat /sys/kernel/security/lsm; mount | grep "proc on"; ls /sys/fs/selinux/policy_capabilities | tr "\n" " "
echo "--net"; ls /proc/net/xt_* ; cat /proc/net/ip_tables_matches | tr "\n" " "; cat /proc/net/ip_tables_targets | tr "\n" " "; ip rule | head -12; ls /sys/fs/bpf | head -80 | tr "\n" " "
echo "--dbg"; ls /sys/fs/pstore; ls /sys/kernel/tracing/instances; ls /sys/module/ramoops/parameters; ls /proc/device-tree; ls /sys/kernel/debug 2>/dev/null | head -3
echo "--usb"; ls /config 2>/dev/null; ls /config/usb_gadget 2>/dev/null; ls /sys/class/android_usb 2>&1; ls /sys/class/udc; ls /config/usb_gadget/g1/functions 2>/dev/null
echo "--fs"; ls /sys/fs/fuse /sys/fs/fuse/features /sys/fs/incremental-fs /sys/fs/incremental-fs/features /sys/fs/erofs /sys/fs/f2fs/features 2>/dev/null | tr "\n" " "; dmsetup 2>/dev/null; dmctl list devices | head -20; cat /proc/misc | tr "\n" ";"
