#!/bin/bash
# t34f.sh - compare video codecs and decoders, then observe codec resources and DMA buffers during a run
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/34-mediacodec; . ../lib.sh
push bin/clip
for o in "-n 120" "-n 120 -m video/hevc" "-n 120 -m video/hevc -d c2.android.hevc.decoder" "-n 120 -m video/av01" "-n 120 -m video/av01 -d c2.android.av1.decoder"; do echo "== $o"; sh_user "timeout 60 $T/clip $o $T/clip.mp4" | grep -v ^file; done
(sh_user "$T/clip -n 1500 $T/clip.mp4" >/dev/null) &
sleep 3
sh_root 'dumpsys media.resource_manager | sed -n "/Processes:/,/Process Pid/p"; ps -A -o PID,NAME,%CPU | grep -E "swcodec|clip|c2-serv|extractor"; P=$(pidof media.swcodec); ls -l /proc/$P/fd | grep -oE "/dmabuf[^ ]*|/dev/[a-z_/]*" | sort | uniq -c; dumpsys media.swcodec 2>&1 | head -5; dumpsys android.hardware.media.c2.IComponentStore/software | head -30'
wait
sh_user "rm $T/clip $T/clip.mp4"
