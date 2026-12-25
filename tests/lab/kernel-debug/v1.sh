#!/bin/bash
# v1.sh - count the reserved fields, the hooks and the lines of the drivers.
# Used by: ch. 45b, numbers of the text.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
H=$LAB/w/h; S=$H/../src/ack-7db742ad9d16; A=$H/../aosp; W=$H/web; F=$H/ackdiff/files
echo "kabi reserve: $(grep -rhoE 'ANDROID_KABI_RESERVE\([0-9]+\)' $S/include $S/kernel $S/fs $S/net $S/mm $S/drivers $S/block $S/security $S/sound --include='*.h' | wc -l) files $(grep -rlE 'ANDROID_KABI_RESERVE\([0-9]+\)' $S/include $S/kernel $S/fs $S/net $S/mm $S/drivers $S/block $S/security $S/sound --include='*.h' | wc -l)"; grep -rnE 'ANDROID_KABI_USE2?\(|ANDROID_BACKPORT_USE\(' $S --include='*.h' --include='*.c' | grep -v android_kabi.h | cut -c60-200
echo "vendor/oem: $(grep -rhoE 'ANDROID_(VENDOR|OEM)_DATA(_ARRAY)?\(' $S --include='*.h' | wc -l)"
echo "binder upstream rust:"; ls $H/up618/linux-6.18.32/drivers/android/binder | tr '\n' ' '
grep -E '"drivers/android/binder.c"|uapi/linux/android/binder.h' $H/dstat.json | head; python3 -I -c "
import json
for r in json.load(open('$H/dstat.json')):
    if r[0] in ('drivers/android/binder.c','include/uapi/linux/android/binder.h','drivers/android/binder/prio.rs','drivers/android/binder/thread.rs') or r[0].startswith('fs/fuse/fuse_bpf') : print(r)"
echo "== psi"; grep -n "psi_partial_stall_ms\|psi_complete_stall_ms\|DEF_PARTIAL_STALL\|DEF_COMPLETE_STALL\|PSI_WINDOW" $A/system/memory/lmkd/lmkd.cpp | head -8
echo "== heaps ctx"; grep -rn "dma_heap" $A/system/sepolicy/private/file_contexts
echo "== susp"; sed -n 290,330p $A/system/hardware/interfaces/suspend/aidl/default/SystemSuspend.cpp
echo "== el2"; grep -rhoE "pkvm_load_el2_module\w*" $S/arch/arm64/include $S/arch/arm64/kvm | sort | uniq -c | head -3
echo "== pmsg"; grep -n "debuggable\|LOG_ID" $A/system/logging/liblog/pmsg_writer.cpp | head
echo "== ashmem fallback"; grep -n "use_memfd()\|memfd_create_region\|open_ashmem\|return -1" $A/system/core/libcutils/ashmem-dev.cpp | head -20
echo "== headers"; for f in drivers/misc/uid_sys_stats.c drivers/cpufreq/cpufreq_times.c drivers/md/dm-default-key.c drivers/md/dm-user.c fs/incfs/main.c net/netfilter/xt_quota2.c kernel/power/wakeup_reason.c drivers/usb/gadget/function/android_f_accessory.c mm/gcma.c; do echo "$f: $(grep -m2 -iE 'copyright' $S/$f | tr '\n' '|')"; done
