#!/bin/bash
# t33d.sh - observe ALSA parameters, AudioFlinger tracks, AAudio state and real-time threads during playback
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/33-aaudio-tone; . ../lib.sh
push bin/tone
(sh_user "$T/tone -m none -t 2 -v 0" >/dev/null) &
sleep 1.2
sh_root "cat /proc/asound/card0/pcm0p/sub0/hw_params /proc/asound/card0/pcm0p/sub0/status"
sh_root "dumpsys media.audio_flinger" | grep -A48 'name AudioOut_D' | grep -A6 -iE 'Tracks|Standby:|Frames written|latency'  | cut -c1-200
wait
(sh_user "$T/tone -m low -t 2 -v 0" >/dev/null) &
sleep 1
sh_root "dumpsys media.aaudio" | head -40
sh_root "ps -AT -o PID,TID,CLS,RTPRIO,PRI,NAME,CMD" | grep -iE '^ *PID|audioserver|audio.service' | grep -E 'PID|FF|RT' 
wait
