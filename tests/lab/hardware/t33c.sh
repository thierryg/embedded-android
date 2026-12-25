#!/bin/bash
# t33c.sh - list and play through the audio HAL with the halplay example, then read its logs
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/33-audio-hal; . ../lib.sh
push bin/halplay
sh_root "$T/halplay -l"
sh_root "$T/halplay"
adb logcat -d -s AHAL_Module:* AHAL_Stream:* AHAL_StreamOut:* | tail -5 | cut -c1-200
