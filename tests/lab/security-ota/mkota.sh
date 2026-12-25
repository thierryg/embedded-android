#!/bin/bash
# mkota.sh - version 2 of system_dlkm, its vbmeta, two target-files directories, three packages
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
set -eu
G=$LAB/w/g44
export PATH=$G/otatools/bin:$PATH
sed -i 's/--partition_size 0/--partition_size "${3:-0}"/' "$G/tool/mkimg.sh"
size=$(stat -c %s "$G/tf/IMAGES/system_dlkm.img")
bash "$G/tool/mkimg.sh" "$G/x1/system_dlkm" "$G/x1/rebuilt.img" "$size" >/dev/null
cmp "$G/x1/rebuilt.img" "$G/tf/IMAGES/system_dlkm.img" && echo "version 1 rebuilt: identical"
# version 2: a new file, new build number and date
mkdir -p "$G/x2"
[ -d "$G/x2/system_dlkm" ] || cp -r "$G/x1/system_dlkm" "$G/x2/system_dlkm"
printf 'opal release 2\n' > "$G/x2/system_dlkm/etc/opal-release"
sed -i 's/17174557$/17174558/; s/build.date.utc=1796846935/build.date.utc=1796933335/; s/Wed Dec  9 20:08:55 UTC 2026/Thu Dec 10 20:08:55 UTC 2026/' "$G/x2/system_dlkm/etc/build.prop"
diff -r "$G/x1/system_dlkm" "$G/x2/system_dlkm" || true
M=$G/tf/META
grep -q opal-release "$M/system_dlkm_filesystem_config.txt" || true
