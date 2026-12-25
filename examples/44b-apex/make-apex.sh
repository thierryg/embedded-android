#!/bin/bash
# make-apex.sh - version 372900000 of a real module, com.android.tzdata, with one more file.
#
# Usage: make-apex.sh        the result is $AA_WORK/apex/com.android.tzdata-2.apex
#
# The device accepts it because the module is signed by the keys of the source tree, which are
# public. A product must replace them (sign_target_files_apks): this script shows why. The tools
# come from otatools.zip of the build, by ranges (90 MB, once).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../lib.sh"
name=com.android.tzdata
version=372900000
work=$AA_WORK/apex
tools=$work/tools-$CF_BUILD
mkdir -p "$work"
cd "$work"
[ -f "$AA_WORK/tools/sdk/public/android.jar" ] || "$here/../toolchain.sh"
# tool COMMAND...: run a tool of the build, in the container of the examples
tool() { "$here/../container.sh" env PATH="$tools/bin:/usr/bin:/bin" "$@"; }

[ -x "$tools/bin/apexer" ] || {
    echo "tools of the build $CF_BUILD"
    "$here/../44-ota/remote-zip.sh" get \
        "https://ci.android.com/builds/submitted/$CF_BUILD/$CF_TARGET/latest/raw/otatools.zip" "$tools" \
        '^(bin/(apexer|aapt2|avbtool|debugfs_static|e2fsdroid|mke2fs|resize2fs|sefcontext_compile|soong_zip|zipalign)$|lib64/)' >/dev/null
    chmod +x "$tools"/bin/*
}
# The revision of system/timezone in the manifest of the build
revision=998e33760cb22ff07437e654e56a5cee21ce587b
for file in pem pk8 x509.pem avbpubkey; do
    [ -s "$name.$file" ] || curl -fsS "https://android.googlesource.com/platform/system/timezone/+/$revision/apex/$name.$file?format=TEXT" |
        base64 -d > "$name.$file"
done

# [snippet:unpack]
# The module of the device: a ZIP archive that contains the image of a file system.
if [ ! -f $name.apex ]; then
    sh_root "base64 /system/apex/$name.apex" | base64 -d > $name.apex.part
    mv $name.apex.part $name.apex
fi
rm -rf "$work/files" "$work/parts"
mkdir files parts
unzip -q $name.apex -d parts
tool debugfs_static -R "rdump / files" parts/apex_payload.img 2>/dev/null
rm -r files/apex_manifest.pb files/lost+found       # apexer writes them again
# [/snippet]

# [snippet:pack]
echo "opal: time zones, version 2" > files/etc/opal.txt
# The manifest, in protobuf: field 1 is the name (a string), field 2 the version (a varint).
varint() {
    local n=$1
    while [ "$n" -gt 127 ]; do printf "\\x$(printf %x $((n & 127 | 128)))"; n=$((n >> 7)); done
    printf "\\x$(printf %x "$n")"
}
{ printf '\x0a'; varint ${#name}; printf '%s\x10' $name; varint $version; } > manifest.pb
# Label, owner, and mode of each file: an image has no umask and no default policy.
printf '(/.*)?         u:object_r:system_file:s0\n/etc(/.*)?     u:object_r:system_zoneinfo_file:s0\n' > contexts
{
    echo "/ 1000 1000 0755"
    echo "/apex_manifest.pb 1000 1000 0644"
    (cd files && find . -mindepth 1 -type d -printf '/%P 0 2000 0755\n' -o -type f -printf '/%P 0 0 0644\n')
} > fs_config
cat > manifest.xml <<X
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="$name"
    android:versionCode="$version" android:versionName="opal-2">
    <application android:hasCode="false" />
</manifest>
X
# pack KEY.pem KEY.pub: apexer makes the image, its hash tree, and its AVB signature
pack() {
    tool apexer --force --manifest manifest.pb --android_manifest manifest.xml \
        --file_contexts contexts --canned_fs_config fs_config --payload_fs_type ext4 \
        --key "$1" --pubkey "$2" --min_sdk_version 33 --target_sdk_version 37 \
        --android_jar_path "$AA_WORK/tools/sdk/public/android.jar" \
        --apexer_tool_path "$tools/bin" files unsigned.apex
    tool zipalign -f 16384 unsigned.apex aligned.apex
}
# seal FILE: the archive is an APK, signed with the second key. The image must stay on a page of
# 16 KB, because it is mounted from inside the archive.
seal() {
    tool apksigner sign --alignment-preserved true --min-sdk-version 33 --v1-signing-enabled false \
        --key $name.pk8 --cert $name.x509.pem --out "$1" aligned.apex
}
# pad: the size must be a multiple of 4096, because apexd maps the blocks of the file. The filling
# is a comment at the end of the archive; the last two bytes of an archive are its length.
pad() {
    local rest
    seal sized.apex
    rest=$(((4096 - $(stat -c %s sized.apex) % 4096) % 4096))
    truncate -s -2 aligned.apex
    printf "\\x$(printf %x $((rest & 255)))\\x$(printf %x $((rest >> 8)))" >> aligned.apex
    head -c $rest /dev/zero >> aligned.apex
}

pack $name.pem $name.avbpubkey
pad
seal $name-2.apex
# [/snippet]

# Two bad modules: one byte of a file changed after the AVB signature, and an unknown AVB key.
at=$(grep -abo "opal: time zones" aligned.apex | head -1 | cut -d: -f1)
printf 'O' | dd of=aligned.apex bs=1 seek="$at" conv=notrunc 2>/dev/null
seal corrupt.apex
[ -f other.pem ] || {
    openssl genrsa -out other.pem 4096 2>/dev/null
    tool avbtool extract_public_key --key other.pem --output other.avbpubkey
}
pack other.pem other.avbpubkey
pad
seal other-key.apex
rm -f unsigned.apex aligned.apex sized.apex ./*.idsig
stat -c '%s %n' $name.apex $name-2.apex corrupt.apex other-key.apex
