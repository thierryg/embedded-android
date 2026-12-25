#!/bin/bash
# t34b.sh - run the MediaCodec clip example and collect its exit status and codec logs
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/34-mediacodec; . ../lib.sh
adb logcat -c
adb shell "timeout 10 $T/clip $T/clip.mp4; echo status \$?" 2>&1
adb logcat -d | grep -iE 'codec|clip|C2|muxer|DEBUG' | tail -30 | cut -c1-190
