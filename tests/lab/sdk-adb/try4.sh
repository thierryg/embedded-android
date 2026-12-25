#!/bin/bash
# try4.sh - try the profiling and memory tools of the device: simpleperf, perfetto, procrank, showmap, debuggerd
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
. $LAB/tmpI/env
t() { echo "--- $*"; timeout 40 bash $C sh "$*" </dev/null 2>&1 | grep -v "^\s*$" | head -${N:-4} | cut -c1-150; }
N=40 t 'simpleperf help | cut -c1-110'
N=14 t 'simpleperf help record | grep -E "^ *-(a|p|t|e|f|g|o|-app|-duration|c|-call-graph|-trace-offcpu)( |$)"'
t 'simpleperf list hw | head; cat /proc/sys/kernel/perf_event_paranoid; getprop security.perf_harden'
N=20 t 'which perfetto traced simpleperf atrace procrank showmap librank meminfo memtrack am strace ltrace heapprofd valgrind tcpdump iorap lsof vmstat iostat top uptime schedtool taskset chrt vmtouch dumpsys iotop perf bpftool bpftrace cat nice ionice bootchartd'
t 'procrank | head -4'; t 'showmap -a $(pidof -s logd) | head -4'; t 'librank -h | head -3'
t 'am profile start com.android.systemui /data/local/tmp/x.trace; sleep 1; am profile stop com.android.systemui; ls -l /data/local/tmp/x.trace; rm /data/local/tmp/x.trace'
N=12 t 'perfetto --help 2>&1 | grep -E "^ +-|time|size" | head -12'
t 'cd /data/local/tmp; perfetto -t 2s -o /data/misc/perfetto-traces/I.pftrace sched freq binder_driver am wm 2>&1 | tail -2; ls -l /data/misc/perfetto-traces/I.pftrace; rm /data/misc/perfetto-traces/I.pftrace'
t 'cat /proc/pressure/memory; cat /sys/block/zram0/mm_stat; ls /sys/kernel/tracing | head -3'
t 'debuggerd -b $(pidof -s logd) | head -3; getprop -T | grep -E "wrap\." | head -2; setprop libc.debug.malloc.program x 2>&1; setprop libc.debug.malloc.program ""'
t 'dumpsys meminfo -h | head -20'; N=20 t 'dumpsys gfxinfo -h; dumpsys procstats -h | head -12'
