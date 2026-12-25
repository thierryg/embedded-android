#!/bin/bash
# quiet.sh - wait for a quieter machine, then run bench-copy.sh.
# Used by: ch. 47, table of the ten images.
# wait for a quieter machine (at most 90 minutes), then run the benchmark of chapter 47
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w; H=$AA_WORK/h
cp $REPO/examples/47-filesystems/bench.sh $H/bench-copy.sh
cd $REPO/examples/47-filesystems
for i in $(seq 90); do [ "$(cut -d. -f1 /proc/loadavg)" -lt 7 ] && break; sleep 60; done
cat /proc/loadavg > $H/q1.log; ./bench.sh /dev/shm/aaH/img >> $H/q1.log 2>&1; cat /proc/loadavg >> $H/q1.log
./bench.sh /dev/shm/aaH/img 250 10000 > $H/q2.log 2>&1; cat /proc/loadavg >> $H/q2.log
