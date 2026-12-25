#!/bin/bash
# mkimg.sh SRCDIR OUT - build a system_dlkm image (erofs + hash tree) as build_image.py does
# Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples.
: "${REPO:?}" "${AA_WORK:?}"
set -eu
G=$AA_WORK/g44
export PATH=$G/otatools/bin:$PATH
M=$G/tf/META
uuid=$(dump.erofs "$G/tf/IMAGES/system_dlkm.img" 2>/dev/null | awk '/UUID/ {print $3}')
rm -f "$2"
mkfs.erofs -z lz4hc,9 --compress-hints "$M/system_dlkm_erofs_compress_hints.txt" -b 4096 \
  --mount-point system_dlkm --fs-config-file "$M/system_dlkm_filesystem_config.txt" \
  --file-contexts "$M/file_contexts.bin" -T 1230768000 -U "$uuid" "$2" "$1" | tail -3
size=$(stat -c %s "$2"); echo "filesystem $size bytes"
read -r -a args <<<"$(sed -n 's/^avb_system_dlkm_add_hashtree_footer_args=//p' "$M/misc_info.txt")"
salt=$(avbtool info_image --image "$G/tf/IMAGES/system_dlkm.img" | awk '/Salt/ {print $2}')
avbtool add_hashtree_footer --image "$2" --partition_name system_dlkm --partition_size "${3:-0}" --salt "$salt" "${args[@]}"
stat -c '%s %n' "$2"
