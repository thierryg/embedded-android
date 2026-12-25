#!/bin/bash
# t34d.sh - investigate a blocked clip process with wchan, debuggerd stacks, top and logcat
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/34-mediacodec; . ../lib.sh
push bin/clip
adb logcat -c
(adb shell "timeout 8 $T/clip -n 10 $T/clip.mp4; echo status \$?" 2>&1) &
sleep 5
sh_root 'P=$(pidof clip); cat /proc/$P/wchan; echo; cat /proc/$P/stat | cut -c1-150; debuggerd -b $P | head -40; top -b -n 1 | head -14'
wait
adb logcat -d | grep -iE 'codec|clip|C2|muxer' | grep -v DEBUG | tail -25 | cut -c1-190
