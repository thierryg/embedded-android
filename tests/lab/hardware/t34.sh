#!/bin/bash
# t34.sh - encode and decode a test clip with MediaCodec in several video formats and sizes
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/34-mediacodec; . ../lib.sh
push bin/clip
for o in "" "-m video/hevc" "-m video/x-vnd.on2.vp9" "-m video/av01" "-s 1280x720"; do echo "== $o"; sh_user "timeout 40 $T/clip $o $T/clip.mp4"; done
