#!/bin/bash
# q10.sh - count and sample Android kernel commit subjects by topic, such as sched, binder or f2fs
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
H=$LAB/w/h; cd $H/ackgit
for k in "sched:" "proxy" "latency_nice\|latency nice" "page_pinner\|page pinner" "sdcardfs" "uclamp\|util.clamp" "f2fs:" "dm-user\|dm-bow\|dm-default-key" "selinux" "perf" "shadow call" "minidump\|memshare" "trusty" "wakeup" "lru_gen\|mglru" "binder: " "ashmem" "timerfd" "bluetooth"; do echo "== $k ($(grep -ic "ANDROID.*\($k\)" ../subj.txt))"; grep -i "ANDROID.*\($k\)" ../subj.txt | cut -c1-130 | sort -u | head -6; done
