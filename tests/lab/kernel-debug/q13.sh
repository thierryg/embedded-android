#!/bin/bash
# q13.sh - check which old Android kernel features remain in the sources, and hardening options
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
H=$LAB/w/h; F=$H/ackdiff/files; A=$H/../aosp; S=$H/../src/ack-7db742ad9d16; D=$H/dd.sh
for s in PARANOID_NETWORK qtaguid sdcardfs SPECULATIVE_PAGE_FAULT page_pinner PAGE_PINNER ANDROID_LOW_MEMORY_KILLER ANDROID_LOGGER ANDROID_TIMED ANDROID_ALARM_DEV SWITCH_GPIO last_kmsg latency_nice "CONFIG_ION" android_f_audio_source RAM_CONSOLE; do printf "%-28s %s\n" "$s" "$(grep -rlI -- "$s" $S --include='*.[ch]' --include=Kconfig --include='*.rs' --include='*defconfig' 2>/dev/null | wc -l)"; done
echo "== perf"; $D kernel/events/core.c 30 "^\+" | head -12
echo "== paranoid in user space"; grep -rn "perf_event_paranoid" $A/system/core/rootdir/init.rc $A/system/core/init/*.cpp 2>/dev/null | cut -c60-200 | head
echo "== hw prot"; grep -E "CONFIG_(CFI|CFI_CLANG|SHADOW_CALL_STACK|INIT_STACK_ALL_ZERO|INIT_ON_ALLOC|HARDENED_USERCOPY|SLAB_FREELIST|RANDOMIZE|BUG_ON_DATA|FORTIFY|UBSAN|LIST_HARDENED|STATIC_USERMODE|SECCOMP|BPF_UNPRIV|KASAN|KFENCE|MODULE_SIG|DEBUG_LIST|SECURITY_DMESG|STRICT)" $H/../data/kconfig.txt | cut -c1-90 | tr '\n' ' '
echo; echo "== sm8 vendor hook users in arm64 lists"; ls $H/gki | head -40 | tr '\n' ' '
echo "== page size compat"; sed -n 1,60p $F/mm/page_size_compat.c | grep -E "^ \*" | head -20
echo "== gcma"; sed -n 1,60p $F/mm/gcma.c | grep -E "^ \*" | head -30
