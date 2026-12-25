#!/bin/bash
# q14.sh - read sources of lmkd, mmd, Rust binder, ashmem, dma-buf statistics and GCMA
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
H=$LAB/w/h; F=$H/ackdiff/files; A=$H/../aosp; S=$H/../src/ack-7db742ad9d16
echo "== lmkd README"; sed -n 1,30p $A/system/memory/lmkd/README.md | cut -c1-200
echo "== reaper"; grep -n "process_mrelease\|pidfd_send_signal\|cgroup.kill" $A/system/memory/lmkd/*.cpp | cut -c70-190 | head
echo "== mmd"; ls $A/system/memory/mmd; grep -n "zram_\|mmd\." $A/system/memory/mmd/README.md | head -12
echo "== rust binder"; ls $S/drivers/android/binder | tr '\n' ' '; wc -l $S/drivers/android/binder/*.rs | tail -1; wc -l $S/drivers/android/*.c | tail -8
echo "== binder in upstream 6.18"; ls $H/up618/linux-6.18.32/drivers/android 2>/dev/null | tr '\n' ' '
echo "== ashmem rust"; wc -l $S/drivers/staging/android/* | tail -8; cat $S/drivers/staging/android/Kconfig | head -20
echo "== meminfo dmabuf"; ls $A/system/memory/libmeminfo/libdmabufinfo; grep -rn "dmabuf_rss\|bpf" $A/system/memory/libmeminfo/libdmabufinfo/*.cpp | cut -c80-200 | head -8
