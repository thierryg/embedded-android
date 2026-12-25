#!/bin/bash
# measure.sh - the measurements of the chapter: copy /system/{bin,lib64,etc} of the device, make
# the images, read them from a fast disk, then from a disk limited to 250 MB/s.
set -euo pipefail
cd "$(dirname "$0")"
. ../env.sh
[ -d "$AA_WORK/fsdir" ] || {
    mkdir -p "$AA_WORK/fsdir.new"
    ../cuttlefish/cvd.sh adb exec-out su root tar -C /system -cf - bin lib64 etc |
        tar -C "$AA_WORK/fsdir.new" -xf -
    mv "$AA_WORK/fsdir.new" "$AA_WORK/fsdir"
}
./kernel.sh
work=$(mktemp -d /dev/shm/fs.XXXX)
trap 'rm -rf "$work"' EXIT
./images.sh "$AA_WORK/fsdir" "$work"
echo; echo "storage without limit"; ./bench.sh "$work"
echo; echo "storage of 250 MB/s and 10000 requests/s"; ./bench.sh "$work" 250 10000
