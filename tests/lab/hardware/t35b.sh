#!/bin/bash
# t35b.sh - compare two ways to copy a JPEG, then dump camera state during a burst
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/35-camera-burst; . ../lib.sh
push bin/burst
sh_user "cat $T/burst.jpg" > $AA_WORK/build/burst.jpg; file $AA_WORK/build/burst.jpg
adb exec-out cat $T/burst.jpg > $AA_WORK/build/burst2.jpg; file $AA_WORK/build/burst2.jpg
(sh_user "$T/burst -c 1 -n 32" > /dev/null) &
sleep 1.6
sh_root 'dumpsys media.camera > /data/local/tmp/cam-dump.txt; ls -l /proc/$(pidof android.hardware.camera.provider@2.7-service-google)/fd | grep -oE "/dmabuf[^ ]*|/dev/[a-z_/0-9]*" | sort | uniq -c; ps -T -p $(pidof cameraserver) -o TID,SCH,NI,CMD'
wait
adb exec-out cat $T/cam-dump.txt > $LAB/tmpF/camrun.txt
sh_root "rm /data/local/tmp/cam-dump.txt"
sh_user "rm $T/burst $T/burst.jpg"
