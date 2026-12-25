#!/bin/bash
# c-drivers.sh - compare the Rust and C binder drivers: boot with binder.impl, then run a benchmark
export CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
C=$1
trap '$C stop' EXIT
for impl in rust c; do
  timeout 240 $C start --extra_kernel_cmdline="binder.impl=$impl" || exit 1
  sleep 60
  echo "== asked: $impl"
  $C sh 'cat /sys/module/binder/parameters/impl; dmesg | grep -i binder | head -12; uptime'
  $C adb push push/C2-meterd /data/local/tmp/meterd | tail -1; $C adb push push/C2-meter /data/local/tmp/meter | tail -1
  timeout 200 $C sh 'cd /data/local/tmp; ./meterd >/dev/null 2>&1 & sleep 1; for i in 1 2 3; do ./meter bench 5000; done; kill $!; ls /sys/kernel/tracing/events/binder | wc -l; cat /dev/binderfs/features/*; ls /dev/binderfs/features; dumpsys --clients SurfaceFlinger; dumpsys --thread SurfaceFlinger'
  timeout 60 $C stop; sleep 3
done
