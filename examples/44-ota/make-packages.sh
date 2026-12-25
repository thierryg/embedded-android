#!/bin/bash
# make-packages.sh - two real packages for the build that runs in the virtual device.
#
# Usage: make-packages.sh             $AA_WORK/ota/full.zip and $AA_WORK/ota/incremental.zip
#        make-packages.sh --refused   also three packages that the device must refuse
#        make-packages.sh --signer    also signed-outside.zip, whose payload is signed by signer.sh
#        make-packages.sh --complete  also the two packages with all the partitions: 1.2 GB to
#                                     download, 5 GB of disk, several minutes
#
# Both packages install "version 2" of a small partition, system_dlkm, with one more file,
# /system_dlkm/etc/opal-release, a new build number and a new date. They are partial updates:
# the other partitions do not change. The tools and the parameters of the build come from its
# artifacts on ci.android.com, by ranges (170 MB, once); the signatures use the public test keys
# of AOSP, which the device accepts because it was built with them.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../env.sh"
out=$AA_WORK/ota
tools=$out/tools-$CF_BUILD
v1=$out/target-files-1 v2=$out/target-files-2
base=https://ci.android.com/builds/submitted/$CF_BUILD/$CF_TARGET/latest/raw
product=${CF_TARGET%-*}
key=build/make/target/product/security/testkey
parts="system_dlkm vbmeta_system_dlkm"
mkdir -p "$out"
cd "$out"

# tool COMMAND...: run a tool of the build, in the container of the examples
tool() { (cd "$tools" && "$here/../container.sh" env PATH="$tools/bin:/usr/bin:/bin" "$@"); }

[ -x "$tools/bin/unpack_bootimg" ] || {
    echo "tools of the build $CF_BUILD"
    "$here/remote-zip.sh" get "$base/otatools.zip" "$tools" \
        '^(bin/(ota_from_target_files|delta_generator|ota_extractor|unpack_bootimg|lz4|toybox|avbtool|mkfs.erofs|fsck.erofs|fec|zip2zip)$|lib64/|framework/signapk.jar|build/make/target/product/security/testkey|external/avb/test/data/testkey_rsa4096.pem)' >/dev/null
    chmod +x "$tools"/bin/*
}
[ -f "$v1/complete" ] || {
    echo "parameters of the build $CF_BUILD"
    "$here/remote-zip.sh" get "$base/$product-target_files-$CF_BUILD.zip" "$v1" \
        '^(META/|IMAGES/(vbmeta_)?system_dlkm\.img$|[A-Z_]+/(etc/)?build\.prop$)' >/dev/null
    touch "$v1/complete"
}

# [snippet:image]
# image DIRECTORY TARGET-FILES: the file system and its hash tree, as build_image.py makes them
image() {
    local meta=$2/META img=$2/IMAGES/system_dlkm.img arguments uuid salt size
    size=$(stat -c %s "$v1/IMAGES/system_dlkm.img")
    uuid=$(xxd -s $((1024 + 48)) -l 16 -p "$v1/IMAGES/system_dlkm.img" |
        sed -E 's/(.{8})(.{4})(.{4})(.{4})(.{12})/\1-\2-\3-\4-\5/')
    salt=$(tool avbtool info_image --image "$v1/IMAGES/system_dlkm.img" | awk '/Salt/ { print $2; exit }')
    rm -f "$img.new"
    tool mkfs.erofs -z lz4hc,9 --compress-hints "$meta/system_dlkm_erofs_compress_hints.txt" \
        --mount-point system_dlkm --fs-config-file "$meta/system_dlkm_filesystem_config.txt" \
        --file-contexts "$meta/file_contexts.bin" -T 1230768000 -U "$uuid" "$img.new" "$1" >/dev/null
    read -r -a arguments <<<"$(sed -n 's/^avb_system_dlkm_add_hashtree_footer_args=//p' "$meta/misc_info.txt")"
    tool avbtool add_hashtree_footer --image "$img.new" --partition_name system_dlkm \
        --partition_size "$size" --salt "$salt" "${arguments[@]}"
}
# [/snippet]

[ -d "$out/files-1" ] || tool fsck.erofs --extract="$out/files-1" "$v1/IMAGES/system_dlkm.img" >/dev/null
# The recipe is right if it gives the image of the build, byte for byte.
image "$out/files-1" "$v1"
cmp "$v1/IMAGES/system_dlkm.img.new" "$v1/IMAGES/system_dlkm.img" || { echo "the recipe is not exact" >&2; exit 1; }
rm -f "$v1/IMAGES/system_dlkm.img.new"

[ -f "$v2/complete" ] || {
    echo "version 2"
    cp -r "$v1/." "$v2"
    cp -r "$out/files-1/." "$out/files-2"
    echo "opal release 2" > "$out/files-2/etc/opal-release"
    echo "system_dlkm/etc/opal-release 0 0 644 capabilities=0x0" >> "$v2/META/system_dlkm_filesystem_config.txt"
    date=$(sed -n 's/^ro.system_dlkm.build.date.utc=//p' "$out/files-1/etc/build.prop")
    sed -i "s/build.date.utc=$date/build.date.utc=$((date + 86400))/; s/$CF_BUILD$/$((CF_BUILD + 1))/" \
        "$out/files-2/etc/build.prop"
    cp "$out/files-2/etc/build.prop" "$v2/SYSTEM_DLKM/etc/build.prop"
    image "$out/files-2" "$v2"
    mv "$v2/IMAGES/system_dlkm.img.new" "$v2/IMAGES/system_dlkm.img"
    read -r -a arguments <<<"$(sed -n 's/^avb_vbmeta_system_dlkm_args=//p' "$v2/META/misc_info.txt")"
    tool avbtool make_vbmeta_image --output "$v2/IMAGES/vbmeta_system_dlkm.img" \
        --algorithm SHA256_RSA4096 --key external/avb/test/data/testkey_rsa4096.pem \
        --include_descriptors_from_image "$v2/IMAGES/system_dlkm.img" "${arguments[@]}"
    touch "$v2/complete"
}

# [snippet:package]
# package NAME OPTIONS...: the tool of the release engineer, for two partitions only. A product
# never skips the compatibility check; here, most of the files that it reads are missing.
package() {
    local name=$1; shift
    tool ota_from_target_files --skip_compatibility_check --partial "$parts" "$@" "$out/$name" \
        > "$out/$name.log" 2>&1 || { tail -5 "$out/$name.log" >&2; exit 1; }
    echo "$(stat -c %s "$out/$name") $out/$name"
}
package full.zip -k $key "$v2"
package incremental.zip -k $key -i "$v1" "$v2"
# [/snippet]

# [snippet:complete]
# The complete packages. The full one exists: it is an artifact of the build. Its images make
# the "before" of the incremental; the "after" differs only by system_dlkm and its vbmeta.
complete() {
    local full=$out/complete-full.zip name offset
    [ -f "$full" ] || curl -fL --retry 3 -C - -o "$full.part" "$base/$product-ota-$CF_BUILD.zip"
    [ -f "$full" ] || mv "$full.part" "$full"
    offset=$("$here/ota.sh" show "$full" | sed -n 's/^payload.bin: offset \([0-9]*\),.*/\1/p')
    mkdir -p "$out/images"
    tool ota_extractor --payload "$full" --payload_offset "$offset" --output_dir "$out/images"
    for name in "$v1" "$v2"; do
        rm -rf "$name-complete"
        cp -r "$name" "$name-complete"
        cp -ln "$out"/images/*.img "$name-complete/IMAGES/"     # links: the images are not copied
    done
    tool ota_from_target_files --skip_compatibility_check -k $key \
        -i "$v1-complete" "$v2-complete" "$out/complete-incremental.zip" > "$out/complete.log" 2>&1
    stat -c '%s %n' "$full" "$out/complete-incremental.zip"
}
# [/snippet]
[ "${1:-}" != --complete ] || complete

# [snippet:signer]
# The payload is signed by another program, which could be a client of a signing service. The size
# of the signature must be announced: the hash of the payload depends on it.
outside() {
    mkdir -p "$out/hsm"
    cp "$here/signer.sh" "$out/hsm/"                # the container only sees $AA_WORK
    cp "$tools/$key.pk8" "$out/hsm/testkey.pk8"     # in real life, this key is in a safe place
    package signed-outside.zip -k $key --payload_signer "$out/hsm/signer.sh" \
        --payload_signer_args "--keys $out/hsm --key testkey" --payload_signer_maximum_signature_size 256 "$v2"
    tail -2 "$out/hsm/journal"
}
# [/snippet]
[ "${1:-}" != --signer ] || outside
[ "${1:-}" = --refused ] || exit 0
# 1. made for a device that already runs version 2
package other-source.zip -k $key --override_timestamp -i "$v2" "$v1"
# 2. signed with a key that the device does not know
[ -f "$out/unknown.pk8" ] || {
    openssl genpkey -quiet -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$out/unknown.pem"
    openssl pkcs8 -topk8 -nocrypt -outform DER -in "$out/unknown.pem" -out "$out/unknown.pk8"
    openssl req -new -x509 -key "$out/unknown.pem" -out "$out/unknown.x509.pem" -days 3650 -subj "/CN=unknown"
}
package other-key.zip -k "$out/unknown" "$v2"
# 3. older than the system that runs
[ -d "$out/target-files-0" ] || {
    cp -r "$v1/." "$out/target-files-0"
    find "$out/target-files-0" -name build.prop | while read -r file; do
        sed -i -E 's/(build\.date\.utc)=179[0-9]+/\1=1790000000/' "$file"
    done
}
package older.zip -k $key "$out/target-files-0"
