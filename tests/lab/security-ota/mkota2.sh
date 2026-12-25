#!/bin/bash
# mkota2.sh - target-files directories tf1 and tf2, and the packages
# Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
: "${REPO:?}" "${AA_WORK:?}"
set -eu
G=$AA_WORK/g44
export PATH=$G/otatools/bin:$PATH
cd "$G/otatools"
size=$(stat -c %s "$G/tf/IMAGES/system_dlkm.img")
for v in 1 2; do
  t=$G/tf$v
  [ -d "$t" ] || cp -r "$G/tf" "$t"
  [ $v = 1 ] || {
    grep -q opal-release "$t/META/system_dlkm_filesystem_config.txt" ||
      echo 'system_dlkm/etc/opal-release 0 0 644 capabilities=0x0' >> "$t/META/system_dlkm_filesystem_config.txt"
    cp "$t/META/system_dlkm_filesystem_config.txt" "$G/x2/fsconfig.txt"
    sed "s,\$M/system_dlkm_filesystem_config.txt,$G/x2/fsconfig.txt," "$G/tool/mkimg.sh" > "$G/tool/mkimg2.sh"
    bash "$G/tool/mkimg2.sh" "$G/x2/system_dlkm" "$G/x2/system_dlkm.img" "$size"
    cp "$G/x2/system_dlkm.img" "$t/IMAGES/system_dlkm.img"
    cp "$G/x2/system_dlkm/etc/build.prop" "$t/SYSTEM_DLKM/etc/build.prop"
  }
  avbtool make_vbmeta_image --output "$G/x$v/vbmeta_system_dlkm.img" --algorithm SHA256_RSA4096 \
    --key external/avb/test/data/testkey_rsa4096.pem --padding_size 4096 --rollback_index 1796428800 \
    --include_descriptors_from_image "$t/IMAGES/system_dlkm.img"
  cp "$G/x$v/vbmeta_system_dlkm.img" "$t/IMAGES/vbmeta_system_dlkm.img"
done
cmp "$G/tf1/IMAGES/vbmeta_system_dlkm.img" "$G/tf/IMAGES/vbmeta_system_dlkm.img" && echo "vbmeta 1: identical to the build"
cmp "$G/tf2/IMAGES/vbmeta_system_dlkm.img" "$G/tf/IMAGES/vbmeta_system_dlkm.img" || true
$REPO/examples/44-payload/payload.py diff "$G/tf1/IMAGES/system_dlkm.img" "$G/tf2/IMAGES/system_dlkm.img"
parts="system_dlkm vbmeta_system_dlkm"
for kind in full incremental; do
  [ $kind = full ] && src=() || src=(-i "$G/tf1")
  /usr/bin/time -f "$kind: %e s, %M KB" ota_from_target_files --skip_compatibility_check -k build/make/target/product/security/testkey \
     --partial "$parts" "${src[@]}" "$G/tf2" "$G/ota-$kind.zip" > "$G/mk-$kind.log" 2>&1 || { tail -30 "$G/mk-$kind.log"; exit 1; }
  tail -1 "$G/mk-$kind.log"; ls -l "$G/ota-$kind.zip" | awk '{print $5}'
done
