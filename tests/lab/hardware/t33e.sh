#!/bin/bash
# t33e.sh - list the real-time or high priority audio threads while two tones play
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/33-aaudio-tone; . ../lib.sh
(sh_user "$T/tone -m low -c -t 3 -v 0" >/dev/null) & (sh_user "$T/tone -m none -t 3 -v 0" >/dev/null) &
sleep 1.2
sh_root "ps -A -T -o PID,TID,SCH,RTPRIO,NI,NAME,CMD" | awk '/audioserver|audio.service-aidl|tone/ && ($3!=0 || $5<0)' | head -30
wait
sh_user "rm $T/tone"
