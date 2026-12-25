#!/bin/bash
# mkv2.sh - make "version 2" of system_dlkm (one more file) and packages from it
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
set -eu
G=$LAB/w/g44
B=$G/otatools/bin
export PATH=$B:$PATH
cd "$G"
mkdir -p "$G/x1"
[ -d "$G/x1/system_dlkm" ] || { mkdir "$G/x1/system_dlkm"; $B/fsck.erofs --extract="$G/x1/system_dlkm" --overwrite "$G/tf/IMAGES/system_dlkm.img" 2>&1 | tail -2; }
find "$G/x1/system_dlkm" | sed "s,$G/x1/,," | sort | head -12
find "$G/x1/system_dlkm" -name '*.ko' | wc -l
du -sb "$G/x1/system_dlkm"
sed -n 1,200p "$G/tf/META/system_dlkm_erofs_compress_hints.txt" | head -5
grep -E 'dlkm.*(timestamp|size|uuid|reserved)' "$G/tf/META/misc_info.txt" || true
grep -E 'erofs_(pcluster|share|use_leg|block)' "$G/tf/META/misc_info.txt" || true
