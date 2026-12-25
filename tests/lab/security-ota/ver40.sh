#!/bin/bash
# ver40.sh - verify the statements of chapter 40
# Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
: "${REPO:?}" "${AA_WORK:?}"

C=$REPO/examples/cuttlefish/cvd.sh
$C sh 'pm list permissions -f | grep -c "^+ permission:"; pm list permissions -f | grep -c "protectionLevel:dangerous"; pm list permissions -f | grep "protectionLevel:dangerous" | sort | uniq -c; ls -l /data/misc_de/0/apexdata/com.android.permission/ /data/system/access* /data/system/users/0/*perm* /data/misc_de/0/apexdata/com.android.permission/*; ls /apex/com.android.media.swcodec/etc/seccomp_policy; ls /system/etc/default-permissions /product/etc/default-permissions /vendor/etc/default-permissions; ps -AZ | grep swcodec'
cd $AA_WORK/aosp
echo "--- seccomp cause"; grep -rn "seccomp prevented" system/core/debuggerd/libdebuggerd/*.cpp | head -3
echo "--- privapp"; grep -n "not in privileged permission allowlist\|IllegalStateException\|signature permission allowlist\|SignaturePermissionAllowlist\|isDebuggable" frameworks/base/services/permission/java/com/android/server/permission/access/permission/PermissionPolicy.kt | head -20
echo "--- low mem"; grep -n -i "low_memory\|scudo" bionic/libc/Android.bp | head -8
echo "--- scudo"; grep -n "corrupted" external/scudo/standalone/report.cpp | head
echo "--- purpose"; grep -rn "requiresPurpose" frameworks/base/core/res/AndroidManifest.xml | head -5; grep -c "requiresPurpose" frameworks/base/core/res/AndroidManifest.xml
echo "--- multi"; grep -n "PER_USER_RANGE = " frameworks/base/core/java/android/os/UserHandle.java
echo "--- lines"; awk '/^static void SpecializeCommon/{s=NR} s&&/^}/{print NR-s; exit}' frameworks/base/core/jni/com_android_internal_os_Zygote.cpp
echo "--- syscalls"; grep -vcE '^#|^$' bionic/libc/SYSCALLS.TXT; wc -l bionic/libc/SECCOMP_*.TXT
grep -n "io_uring\|keyctl" bionic/libc/SECCOMP_*.TXT bionic/libc/SYSCALLS.TXT
ls frameworks/base/services/core/java/com/android/server/security/advancedprotection/features/
