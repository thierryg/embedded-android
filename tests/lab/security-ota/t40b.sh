#!/bin/bash
# t40b.sh - survey permissions, roles, app ops, hardening properties and advanced protection
pm list permissions -f | grep protectionLevel | sed 's/ *protectionLevel://' | sort | uniq -c | sort -rn | head -40
echo; pm list permissions -g -d | wc -l
cmd role help 2>&1 | head -30
dumpsys role | head -80
echo; ls /system/etc/permissions /product/etc/permissions /system_ext/etc/permissions /vendor/etc/permissions /system/etc/default-permissions /system/etc/sysconfig 2>/dev/null
getprop | grep -E 'control_privapp|memtag|mte|gwp|cfi|debuggable|ro.secure|adb.secure|build.type|ro.build.tags'
appops help 2>&1 | head -40
cmd advanced_protection help
