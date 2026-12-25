#!/bin/bash
# when2.sh - the same for other files.
# Used by: ch. 45b, versions in "Summary: then and now".
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
. <(sed -n 2p $LAB/w/h/when.sh)
t drivers/dma-buf/dma-buf-sysfs-stats.c 5.15 5.16
t drivers/staging/android/ram_console.c 3.6 3.7
t drivers/staging/android/uapi/ion.h 3.18
t drivers/cpufreq/cpufreq_schedutil.c 4.7
t kernel/time/alarmtimer.c 2.6.39 3.0
t kernel/sched/psi.c 4.19 4.20
t arch/arm64/kvm/hyp/nvhe/ffa.c 6.2 6.3
t drivers/virt/gunyah/rsc_mgr.c 6.18
t drivers/misc/uid_sys_stats.c 6.18
t arch/x86/kernel/cfi.c 6.0 6.1 6.2
t drivers/md/dm-verity-target.c 3.3 3.4
t drivers/md/dm-user.c 6.18
t drivers/extcon/extcon_class.c 3.3 3.4
