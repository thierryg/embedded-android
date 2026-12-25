#!/bin/bash
# test.sh - the inventory of the modules of the device; then, if make-apex.sh has run, the
# content of the new module. Nothing is installed: see README.md for that.
cd "$(dirname "$0")" && . ../lib.sh
need_device
name=com.android.tzdata

list=$(./modules.sh)
expect "the runtime, the C library and ART are modules" "^com.android.runtime .* system " "$list"
expect "ART puts jars in the boot class path" "^com.android.art .* B=[1-9]" "$list"
expect "a HAL is a module of vendor" "^com.android.hardware.boot .* vendor .* I=1" "$list"
expect "a pattern selects one module" "^1 modules" "$(./modules.sh "^$name\$")"
number=$(sh_root 'ls /apex | grep "^com" | grep -vc "@"')
[ "$(tail -1 <<<"$list" | cut -d' ' -f1)" = "$number" ] &&
    ok "every directory of /apex is in the list ($number)" || ko "$number directories in /apex, $(tail -1 <<<"$list")"

new=$AA_WORK/apex/$name-2.apex
if [ -f "$new" ]; then
    expect "the module contains the image, its key and two manifests" "^4$" \
        "$(unzip -l "$new" | grep -cE ' (apex_payload.img|apex_pubkey|apex_manifest.pb|AndroidManifest.xml)$')"
    sh_root "unzip -p /system/apex/$name.apex apex_pubkey | sha256sum" | cut -c1-64 > "$AA_WORK/apex/pubkey.sha"
    expect "it is signed with the key of the installed module" "^$(cat "$AA_WORK/apex/pubkey.sha")" \
        "$(unzip -p "$new" apex_pubkey | sha256sum)"
    expect "the other module is signed with another key" "^[0-9a-f]{64}" \
        "$(unzip -p "$AA_WORK/apex/other-key.apex" apex_pubkey | sha256sum | grep -v "$(cat "$AA_WORK/apex/pubkey.sha")")"
    # Position of the image: its local header, 30 bytes, the name, and the extra field (length at byte 28).
    header=$(unzip -Z -v "$new" apex_payload.img | sed -n 's/^ *offset of local header.*: *\([0-9]*\)$/\1/p')
    extra=$(od -An -tu2 -j $((header + 28)) -N 2 "$new" | tr -d ' ')
    expect "the image begins on a page: it is mounted from inside the archive" "^0$" $(((header + 30 + 16 + extra) % 16384))
    expect "the size is a multiple of 4096: apexd maps the blocks of the file" "^0$" $(($(stat -c %s "$new") % 4096))
else
    echo "     no module (make module): the rest is skipped"
fi
finish
