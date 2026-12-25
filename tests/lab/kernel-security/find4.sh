#!/bin/bash
# find4.sh - search the framework for process freezing, compaction and cgroup calls
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp
F=frameworks/base/services/core/java/com/android/server/am
grep -nE "void (freezeProcess|freezeBinder|setProcessFrozen|onProcessFrozen|freezeAppAsync|forceFreeze|unfreeze|compactProcess|enableFreezer)|setProcessFrozen|freezeBinder|setProcessGroup|setMemoryMax|MemHigh|memcg" $F/*.java $F/psc/*.java 2>/dev/null | cut -c1-190 | head -50
ls $F | grep -iE "freez|compact|memory|cgroup"
grep -rnE "setProcessFrozen|setProcessGroup|createProcessGroup|killProcessGroup|sendSignalToProcessGroup" frameworks/base/core/java/android/os/Process.java frameworks/base/core/jni/android_util_Process.cpp frameworks/base/core/jni/com_android_internal_os_Zygote.cpp frameworks/base/core/jni/com_android_server_am*.cpp frameworks/base/services/core/jni/com_android_server_am_*.cpp | cut -c1-190
grep -rn "namespace" system/core/init/README.md | head -20
