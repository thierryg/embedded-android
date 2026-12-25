#!/bin/bash
# hd.sh - print the header comments of source files that the Android kernel adds
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
F=$LAB/w/h/ackdiff/files
for f in mm/gcma.c mm/cleancache.c mm/pgsize_migration.c drivers/md/dm-bow.c drivers/md/dm-user.c drivers/md/dm-default-key.c drivers/misc/uid_sys_stats.c drivers/cpufreq/cpufreq_times.c kernel/power/wakeup_reason.c drivers/android/debug_kinfo.c drivers/usb/gadget/android_configfs_uevent.c net/netfilter/xt_quota2.c fs/fuse/fuse_bpf_backing.c drivers/block/zram/zram_ioctl.c crypto/fips140-module.c; do echo "== $f"; sed -n 1,200p $F/$f | awk '/\/\*/{c=1} c{print} /\*\//{c=0; if(NR>4) n++} n>=2{exit}' | grep -vE "Copyright|GPL|License|^ \* *$|^/\*$|^ \*/$" | head -14 | cut -c1-140; done
