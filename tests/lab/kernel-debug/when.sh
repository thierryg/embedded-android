#!/bin/bash
# when.sh - ask kernel.org in which version a file appeared or disappeared.
# Used by: ch. 45b, versions in "Summary: then and now".
# when.sh - for each file: the HTTP answer of kernel.org for some versions
t(){ f=$1; shift; printf '%-46s' "$f"; for v; do c=$(curl -s -m 30 -o /dev/null -w '%{http_code}' "https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git/plain/$f?h=v$v"); printf ' %s:%s' "$v" "$c"; sleep 0.6; done; echo; }
t drivers/staging/android/binder.c 2.6.28 2.6.29 2.6.32 2.6.33 3.2 3.3 3.18 3.19
t drivers/staging/android/ashmem.c 3.2 3.3 5.17 5.18
t drivers/staging/android/lowmemorykiller.c 2.6.29 3.3 4.11 4.12
t drivers/staging/android/logger.c 3.3 3.18 3.19 4.0
t drivers/staging/android/ram_console.c 2.6.29 3.3 3.4 3.5
t drivers/staging/android/timed_output.c 3.3 4.5 4.6 4.7
t drivers/staging/android/alarm-dev.c 3.3 3.4 3.19 4.0
t drivers/staging/android/ion/ion.c 3.13 3.14 5.10 5.11
t drivers/staging/android/sync.c 3.9 3.10 4.6 4.7
t drivers/dma-buf/sync_file.c 4.6 4.7
t kernel/power/wakelock.c 3.4 3.5
t drivers/android/binderfs.c 4.20 5.0
t drivers/dma-buf/dma-heap.c 5.5 5.6
t drivers/dma-buf/dma-buf-sysfs-stats.c 5.13 5.14 6.17 6.18
t kernel/bpf/dmabuf_iter.c 6.15 6.16
t mm/kfence/core.c 5.11 5.12
t block/blk-crypto.c 5.7 5.8
t drivers/block/ublk_drv.c 5.19 6.0
t fs/fuse/passthrough.c 6.8 6.9
t fs/verity/verify.c 5.3 5.4
t kernel/sched/ext.c 6.11 6.12
t drivers/android/binder/rust_binder_main.rs 6.17 6.18
t drivers/usb/gadget/function/f_accessory.c 3.17 6.18
t drivers/usb/gadget/function/f_fs.c 3.17 6.18
t drivers/firmware/arm_ffa/driver.c 5.13 5.14
t include/linux/android_kabi.h 6.18
