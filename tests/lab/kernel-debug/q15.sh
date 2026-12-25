#!/bin/bash
# q15.sh - read Android kernel changes to cgroups and PSI, and related users in AOSP
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
H=$LAB/w/h; F=$H/ackdiff/files; A=$H/../aosp; S=$H/../src/ack-7db742ad9d16; D=$H/dd.sh
echo "== dmabuf rss struct"; grep -n "struct task_dma_buf_info {" -A16 $S/include/linux/dma-buf.h; grep -rn "dmabuf_rss\|dmabuf_pss" $S/fs/proc/base.c | head -4 | cut -c100-220
echo "== psi unpriv"; $D kernel/sched/psi.c 20 "^[+-]"
echo "== freezer binder"; grep -n "BINDER_FREEZE\|BINDER_GET_FROZEN" $S/include/uapi/linux/android/binder.h
echo "== cgroup diff"; $D kernel/cgroup/cgroup.c 60 "^\+" | head -30; $D kernel/cgroup/cgroup-v1.c 40 "^\+" | head -14; $D kernel/cgroup/freezer.c 40 "^\+" | head
echo "== incfs features"; grep -rn "incfs\|IncFs" $A/system/incremental_delivery -l 2>/dev/null | head -4
echo "== vold: metadata"; grep -n "default-key\|wrappedkey\|DmTargetDefaultKey" $A/system/vold/MetadataCrypt.cpp | head -6
echo "== cuttlefish modules"; adb version >/dev/null 2>&1; grep -oE "^[a-z0-9_]+ " $H/../data/lsmod.txt 2>/dev/null | tr '\n' ' '
echo "== quota2 users"; grep -rn "quota2" $A/system/netd/server/*.cpp $A/packages/modules/Connectivity/netd/*.cpp 2>/dev/null | head -4 | cut -c90-230
echo "== idletimer users"; grep -rn "IDLETIMER" $A/system/netd/server/*.cpp | head -3 | cut -c90-230
echo "== CMA/GCMA config"; grep -E "CONFIG_(GCMA|CMA|CLEANCACHE|PGSIZE|FUSE_IO|BLK_DEV_UBLK|PSI|MEMCG|LRU_GEN|ENERGY|UCLAMP|SCHED_PROXY|SCHED_CLASS_EXT|RT_SOFT|CPUFREQ_DUMMY|EXTCON|USB_CONFIGFS_F|ANDROID)" $H/../data/kconfig.txt | tr '\n' ' '
