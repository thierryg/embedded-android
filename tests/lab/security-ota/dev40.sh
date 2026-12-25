#!/bin/bash
# dev40.sh - read-only outputs for chapter 40
# Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
: "${REPO:?}" "${AA_WORK:?}"

C=$REPO/examples/cuttlefish/cvd.sh
$C sh 'ps -A -o USER,UID,PID,LABEL,NAME | grep -E "launcher3|systemui|settings$|phone$|keystore2|netd$|system_server|zygote|surfaceflinger|webview|sdk" | head -20
echo; for p in 1 $(pidof system_server) $(pidof netd) $(pidof com.android.launcher3); do echo "$(cat /proc/$p/cmdline | tr "\0" " " | cut -c1-30) $(grep -E "CapEff|CapBnd|CapAmb|NoNewPrivs|Seccomp:" /proc/$p/status | tr "\n\t" "  ")"; done
echo; cat /system/etc/init/netd.rc | head -30; grep -rl "capabilities" /system/etc/init /vendor/etc/init /apex/*/etc/*.rc 2>/dev/null | wc -l
echo; pm list permissions -g -f 2>/dev/null | grep -c "permission:"; pm list permissions -f | grep protectionLevel | sed "s/.*protectionLevel://" | sort | uniq -c | sort -rn | head -14
echo; grep -A6 "com.android.launcher3" /system*/etc/permissions/*.xml /product/etc/permissions/*.xml | head -12
echo; pm list users; dumpsys user | grep -E "UserInfo|Type:" | head; getprop | grep -iE "privapp|memtag|heap_tag|secure|debuggable|apex.*sdk"; pm list packages -U | grep -E "launcher3|systemui|shell$|settings$|phone$"
echo; cat /proc/self/mountinfo | wc -l; for p in $(pidof com.android.launcher3) $(pidof system_server); do readlink /proc/$p/ns/mnt; ls /proc/$p/root/data/data 2>/dev/null | wc -l; done; readlink /proc/1/ns/mnt
grep " /data/data\| /data/user\| /data_mirror" /proc/$(pidof com.android.launcher3)/mountinfo | cut -c1-140 | head
cmd appops get com.android.launcher3 | head -8; cmd role get-role-holders android.app.role.HOME; dumpsys package com.android.launcher3 | grep -E "granted=true" | head -8; cmd advanced_protection help | head -20; settings get global hidden_api_policy
'
