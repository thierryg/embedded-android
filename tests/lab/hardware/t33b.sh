#!/bin/bash
# t33b.sh - request exclusive AAudio low latency mode and read the audio messages in logcat
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/33-aaudio-tone; . ../lib.sh
adb logcat -c
sh_user "$T/tone -m low -s exclusive"
adb logcat -d | grep -iE 'aaudio|audio' | cut -c1-210 | head -70
