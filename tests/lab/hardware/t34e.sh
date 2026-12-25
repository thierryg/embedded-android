#!/bin/bash
# t34e.sh - run the ClearKey DRM decryption example on a test clip, with and without option -n
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/34-clearkey; . ../lib.sh
push bin/clearkey; sh_user "$T/clip -n 30 $T/clip.mp4 > /dev/null"
sh_user "timeout 20 $T/clearkey $T/clip.mp4" 2>&1
sh_user "timeout 20 $T/clearkey -n $T/clip.mp4" 2>&1
