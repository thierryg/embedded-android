#!/bin/bash
# t35c.sh - dump camera service requests, thread priorities and DMA buffers during repeated bursts
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/35-camera-burst; . ../lib.sh
push bin/burst
(sh_user "$T/burst -c 1 -n 32;$T/burst -c 1 -n 32;$T/burst -c 1 -n 32;$T/burst -c 1 -n 32" > /dev/null) &
sleep 1
sh_root 'for i in 1 2 3 4 5 6; do dumpsys media.camera > /data/local/tmp/cam-dump.txt; grep -q "InFlight\|In-flight requests:$" /data/local/tmp/cam-dump.txt && grep -q "Stream\[0\]" /data/local/tmp/cam-dump.txt && break; done;  ps -T -p $(pidof cameraserver) -o TID,SCH,NI,CMD; ps -T -p $(pidof android.hardware.camera.provider@2.7-service-google) -o TID,SCH,NI,CMD;ls -l /proc/$(pidof android.hardware.camera.provider@2.7-service-google)/fd | grep -oE "/dmabuf[^ ]*|/dev/[a-z_/0-9]*" | sort | uniq -c'
wait
adb exec-out cat $T/cam-dump.txt > $LAB/tmpF/camrun.txt
sh_root "rm /data/local/tmp/cam-dump.txt"
sh_user "rm $T/burst"
