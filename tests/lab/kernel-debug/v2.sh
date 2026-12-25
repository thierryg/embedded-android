#!/bin/bash
# v2.sh - look for the version of each feature in the pages of kernelnewbies.org.
# Used by: ch. 45b, "Linux X.Y" of the text.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
W=$LAB/w/h/web; cd $W
for v in 4.3 4.10 5.0; do [ -s kn_$v.txt ] || { curl -sSL -m 40 "https://kernelnewbies.org/Linux_$v" | sed 's/<[^>]*>//g' > kn_$v.txt; sleep 1; }; done
g(){ printf "%s [%s]: " "$1" "$2"; grep -oiE ".{0,50}($2).{0,60}" kn_$1.txt | head -2 | tr '\n' '~'; echo; }
g 4.3 "ioctl.{0,20}(command|white|perm)|extended perm"; g 4.10 "uid.{0,20}rout|UID range|per-UID|socket UID"; g 5.0 "energy.aware"; g 5.2 "freezer"; g 5.1 "FUTURE_WRITE"; g 6.1 "cfi"; g 5.3 "utilization clamp|uclamp"; g 5.8 "blk-crypto|inline encryption"; g 6.14 "netlink.{0,20}(xperm|perm)|selinux.{0,40}netlink"
b(){ c=$(curl -s -m 30 -o $LAB/w/h/tmpb -w '%{http_code}' "https://android.googlesource.com/kernel/common/+/refs/heads/$1/$2?format=TEXT"); echo "$1 $2 $c $(base64 -d < $LAB/w/h/tmpb 2>/dev/null | { [ -n "$3" ] && grep -ciE "$3" || wc -l; })"; sleep 3; }
b android13-5.15 mm/page_pinner.c; b android14-6.1 mm/page_pinner.c; b android15-6.6 mm/page_pinner.c; b android12-5.10 mm/Kconfig SPECULATIVE_PAGE_FAULT; b android13-5.15 mm/Kconfig SPECULATIVE_PAGE_FAULT; b android14-6.1 mm/Kconfig SPECULATIVE_PAGE_FAULT
b android13-5.10 include/linux/sched.h latency_nice; b android13-5.15 include/linux/sched.h latency_nice; b android14-6.1 include/linux/sched.h latency_nice; b android14-6.1 include/uapi/linux/sched.h latency_nice
b android-4.14-stable net/netfilter/xt_qtaguid.c; b android11-5.4 fs/sdcardfs/main.c; b android-4.19-stable fs/sdcardfs/main.c; b android11-5.4 include/linux/sched.h latency_nice
