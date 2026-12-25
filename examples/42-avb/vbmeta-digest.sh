#!/bin/bash
# vbmeta-digest.sh - the digest that a bootloader gives to Android, computed from the images.
#
# Usage: vbmeta-digest.sh DIRECTORY        DIRECTORY contains vbmeta.img and the chained images
#
# The same as vbmeta-digest.py, with od, dd, and sha256sum.
set -euo pipefail
[ $# = 1 ] || { sed -n '4p' "$0" | cut -c3- >&2; exit 1; }
work=$(mktemp -d); trap 'rm -r "$work"' EXIT
# number FILE OFFSET SIZE: a big-endian integer
number() { echo $((16#$(od -An -v -tx1 -j "$2" -N "$3" "$1" | tr -d ' \n'))); }

names=(vbmeta)
for ((i = 0; i < ${#names[@]}; i++)); do
    image=$1/${names[i]}.img start=0
    if [ "$(head -c 4 "$image")" != AVB0 ]; then
        footer=$(($(stat -c %s "$image") - 64))
        [ "$(tail -c 64 "$image" | head -c 4)" = AVBf ] || { echo "vbmeta-digest: no vbmeta in $image" >&2; exit 1; }
        start=$(number "$image" $((footer + 20)) 8)
    fi
    authentication=$(number "$image" $((start + 12)) 8)
    size=$((256 + authentication + $(number "$image" $((start + 20)) 8)))
    tail -c +$((start + 1)) "$image" | head -c $size > "$work/one" || true
    cat "$work/one" >> "$work/all"
    printf '%6d %s\n' "$size" "${names[i]}"
    # The descriptors: tag, length, then the content. The tag of a chain is 4.
    at=$((256 + authentication + $(number "$work/one" 96 8)))
    end=$((at + $(number "$work/one" 104 8)))
    while [ $at -lt $end ]; do
        if [ "$(number "$work/one" $at 8)" = 4 ]; then
            names+=("$(tail -c +$((at + 93)) "$work/one" | head -c "$(number "$work/one" $((at + 20)) 4)")")
        fi
        at=$((at + 16 + $(number "$work/one" $((at + 8)) 8)))
    done
done
sha256sum < "$work/all" | cut -d' ' -f1
