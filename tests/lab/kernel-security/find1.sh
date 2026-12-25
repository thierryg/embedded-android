#!/bin/bash
# find1.sh - search AOSP for uses of Landlock, namespaces, minijail and LSM configuration
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp
I=(--include=*.cpp --include=*.c --include=*.rs --include=*.h --include=*.cc --include=*.java --include=*.kt --include=*.bp --include=*.rc --include=*.config --include=*.txt --include=*.xml --include=*.TXT --include=*.py --include=*.te)
echo "== landlock"; timeout 110 grep -rIl "${I[@]}" -i landlock system frameworks packages bionic device kernel external art build | grep -v vmlinux.h | head -20
echo "== unshare"; timeout 110 grep -rIn "${I[@]:0:6}" -E "unshare\(|setns\(|CLONE_NEW[A-Z]+" system frameworks/native frameworks/base/core/jni packages/modules art | grep -viE "vmlinux.h|/tests?/" | cut -c1-160 | head -45
echo "== minijail"; timeout 60 grep -rIl "${I[@]}" minijail system frameworks/native frameworks/av packages device hardware | head -30
echo "== lsm="; timeout 60 grep -rIn "${I[@]}" -E "security/lsm|lsm=|CONFIG_LSM|CONFIG_SECURITY_" system frameworks cts test device kernel packages build | grep -v vmlinux | cut -c1-170 | head -30
