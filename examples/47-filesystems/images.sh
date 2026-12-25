#!/bin/bash
# images.sh - make an image of the same directory with several file systems, and compare them.
#
# Usage: images.sh DIR OUT      writes OUT/NAME.img, prints NAME, size in MB, size in % of DIR
set -euo pipefail
export LC_ALL=C                # a point in the numbers, whatever the language
dir=$(realpath "$1") out=$(realpath -m "$2")
mkdir -p "$out"
PATH=$PATH:/usr/sbin:/sbin
total=$(du -s --apparent-size -B1 "$dir" | cut -f1)

# image NAME COMMAND...: run the command when its program is installed, print the result
image() {
    local name=$1; shift
    command -v "$1" >/dev/null || { echo "$name  skipped: no $1"; return; }
    rm -f "$out/$name.img"
    "$@" >"$out/$name.log" 2>&1 || { echo "$name  FAILED"; tail -3 "$out/$name.log"; return; }
    printf '%-14s %7.1f MB  %3d %%\n' "$name" "$(($(stat -c %s "$out/$name.img") / 100000))e-1" \
        $(($(stat -c %s "$out/$name.img") * 100 / total))
}
printf '%-14s %7.1f MB  100 %%\n' directory "$((total / 100000))e-1"

# [snippet:images]
image ext4         mke2fs -q -t ext4 -O ^has_journal -m 0 -b 4096 -d "$dir" "$out/ext4.img" \
                   $((total * 107 / 100 / 1048576 + 8))M
image erofs-plain  mkfs.erofs "$out/erofs-plain.img" "$dir"
image erofs-lz4    mkfs.erofs -zlz4 "$out/erofs-lz4.img" "$dir"
image erofs-lz4hc  mkfs.erofs -zlz4hc,9 "$out/erofs-lz4hc.img" "$dir"
image erofs-64k    mkfs.erofs -zlz4hc,9 -C65536 "$out/erofs-64k.img" "$dir"
image squash-lz4   mksquashfs "$dir" "$out/squash-lz4.img" -comp lz4 -Xhc -no-progress
image squash-zstd  mksquashfs "$dir" "$out/squash-zstd.img" -comp zstd -no-progress
image squash-xz    mksquashfs "$dir" "$out/squash-xz.img" -comp xz -no-progress
# for raw NAND flash: pages of 2 KB (written by 512 bytes), erase blocks of 128 KB
image ubifs-zstd   mkfs.ubifs -r "$dir" -m 2048 -e 129024 -c 4000 -x zstd -o "$out/ubifs-zstd.img"
image jffs2-zlib   mkfs.jffs2 -r "$dir" -n -s 2048 -e 128KiB -o "$out/jffs2-zlib.img"
# [/snippet]
