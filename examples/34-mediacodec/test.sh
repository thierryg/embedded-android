#!/bin/bash
# test.sh - encode and decode a clip with two formats, and check the quality.
cd "$(dirname "$0")" && . ../lib.sh
need_device
push bin/clip
for mime in video/avc video/av01; do
    out=$(sh_user "timeout 30 $T/clip -n 30 -m $mime $T/clip.mp4")
    echo "$out"
    expect "$mime: 30 frames are encoded" "^encode +c2\..* 30 frames" "$out"
    expect "$mime: 30 frames are decoded" "^decode +c2\..* 30 frames" "$out"
    expect "$mime: they look like the originals" "^quality at least ([4-9][0-9]|3[5-9])\." "$out"
done
expect "the file is an MP4" "ftyp" "$(sh_user "head -c 12 $T/clip.mp4")"
sh_user "rm $T/clip $T/clip.mp4"
finish
