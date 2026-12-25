#!/bin/bash
# measure memory with the framework, then without it, on the second device
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
C=$REPO/examples/cuttlefish/cvd.sh
trap '$C stop' EXIT
date; $C start
sleep 90
echo "== uptime and boot"; $C sh 'cat /proc/uptime; getprop | grep -E "boottime.(zygote|surfaceflinger|init.first|init$|init.sel)|sys.boot_completed|bootanim"; logcat -d -b events | grep -E "boot_progress_(start|preload_start|preload_end|system_run|pms_ready|ams_ready|enable_screen)|sf_stop_boot"'
echo "== with framework"; $C sh 'head -5 /proc/meminfo; grep -E "Slab|KernelStack|PageTables|AnonPages|Mapped:|Swap" /proc/meminfo; ps -A | wc -l; dumpsys meminfo | sed -n "/Total RAM/,\$p"; dumpsys meminfo | sed -n "/Total PSS by OOM/,/Total PSS by category/p" | grep -E "^ +[0-9,]+K: [A-Z]"'
$C sh 'stop; sleep 15; echo "== without framework (stop)"; head -5 /proc/meminfo; grep -E "Slab|KernelStack|PageTables|AnonPages|Mapped:|Swap" /proc/meminfo; ps -A -o ARGS | grep -v "^\[" | wc -l; ps -A -o RSS,ARGS --sort=-rss | grep -v " \[" | head -20'
$C sh 'for s in $(getprop | grep "init.svc\..*running" | sed "s/.*svc\.\([^]]*\)\].*/\1/"); do case $s in ueventd|logd|servicemanager|adbd|lmkd|vold|keystore2|tombstoned|prng_seeder|console) ;; *) stop $s;; esac; done; sleep 8; echo "== minimal"; head -5 /proc/meminfo;  ps -A -o RSS,ARGS | grep -v " \[" '
date
