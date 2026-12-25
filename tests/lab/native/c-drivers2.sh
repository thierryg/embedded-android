#!/bin/bash
# Alternate the two Binder drivers on the second device, with the load of the host.
export CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
C=$1
trap '$C stop' EXIT
for impl in c rust c rust; do
  timeout 240 $C start --extra_kernel_cmdline="binder.impl=$impl" || exit 1
  sleep 40
  echo "== asked: $impl  host load: $(cut -d' ' -f1-3 /proc/loadavg)"
  $C sh 'cat /sys/module/binder/parameters/impl; uptime' | tail -2
  $C adb push push/C2-meterd /data/local/tmp/meterd >/dev/null; $C adb push push/C2-meter /data/local/tmp/meter >/dev/null
  timeout 100 $C sh 'cd /data/local/tmp; ./meterd >/dev/null 2>&1 & sleep 1; for i in 1 2 3; do ./meter bench 5000 | head -3; done; kill $!'
  timeout 60 $C stop; sleep 3
done
