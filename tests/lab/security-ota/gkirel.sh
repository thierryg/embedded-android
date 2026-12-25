#!/bin/bash
# gkirel.sh - images of three GKI releases
# Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples.
: "${REPO:?}" "${AA_WORK:?}"
G=$AA_WORK/g44/gkirel
for b in 16245911:09r1 17093686:12r1 17326263:12r6; do
  id=${b%%:*} n=${b##*:}; mkdir -p "$G/$n"
  for f in boot.img boot-lz4.img system_dlkm.erofs.img system_dlkm.flatten.erofs.img; do
    [ -s "$G/$n/$f" ] || curl -sSfL -o "$G/$n/$f" "https://ci.android.com/builds/submitted/$id/kernel_aarch64/latest/raw/$f" || rm -f "$G/$n/$f"
  done
  ls -l "$G/$n" | awk '{print $5, $9}'
done
df -h /tmp | tail -1
