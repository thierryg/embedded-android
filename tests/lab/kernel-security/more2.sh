#!/bin/bash
# more2.sh - inspect device cgroups, cpusets and seccomp policies, and list system processes under seccomp
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w; cd $LAB/w/aosp
ls test/vts-testcase/kernel/gki 2>/dev/null; find . -name "*gki_compliance*" 2>/dev/null | head
ls packages/modules/Virtualization/guest/kernel 2>/dev/null
grep -n "seccomp\|minijail" -r frameworks/av/media/module/minijail/minijail.cpp | head -8
ls frameworks/av/services/mediacodec/seccomp_policy system/core/init/service_utils.cpp system/core/libprocessgroup/processgroup.cpp frameworks/base/services/core/java/com/android/server/am/CachedAppOptimizer.java frameworks/base/services/core/java/com/android/server/am/MemoryLimiter.java 2>&1 | head
C=$REPO/examples/cuttlefish/cvd.sh
$C sh 'cat /proc/self/attr/current; ls /sys/fs/cgroup; cat /sys/fs/cgroup/cgroup.controllers /sys/fs/cgroup/cgroup.subtree_control; ls /dev/cpuctl /dev/cpuset /dev/blkio | tr "\n" " "; ls /sys/fs/cgroup/apps | head -3; for g in top-app foreground background system-background; do echo $g $(cat /dev/cpuset/$g/cpus) $(cat /dev/cpuctl/$g/cpu.uclamp.max) $(cat /dev/cpuctl/$g/cpu.shares); done; ls /vendor/etc/seccomp_policy /system/etc/seccomp_policy /apex/com.android.media*/etc/seccomp_policy 2>/dev/null | head -20'
grep -E "Seccomp:.*2" $LAB/N/snap.txt | wc -l
python3 - <<'P'
import re
S=open('$LAB/N/snap.txt').read()
t={}
for m in re.finditer(r'/proc/(\d+)/status:(\w+):\s*(.*)',S): t.setdefault(m[1],{})[m[2]]=m[3]
print([ (x['Name'],x['Uid'].split()[0]) for x in t.values() if x.get('Seccomp')=='2' and int(x['Uid'].split()[0])<10000])
P
