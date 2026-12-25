#!/bin/bash
# t35.sh - capture a burst of camera frames and pull one JPEG file
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/35-camera-burst; . ../lib.sh
push bin/burst
adb shell "timeout 30 $T/burst -n 10 -j $T/burst.jpg; echo status \$?" 2>&1
adb pull $T/burst.jpg $AA_WORK/build/burst.jpg
