#!/bin/bash
# test.sh - decode the images of the running device and compare with the tools of Android
cd "$(dirname "$0")" && . ../lib.sh
images=$AA_WORK/cvd
[ -f "$images/super.img" ] || { echo "09-images: SKIP, no images (examples/cuttlefish/cvd.sh fetch)"; exit 0; }
name=aimg-test                                  # inside the directory that the container sees
tmp=$images/$name
mkdir -p "$tmp"
trap 'rm -rf "$images/aimg-test"' EXIT
host() { ../cuttlefish/cvd.sh host "$@" 2>/dev/null; }

# same TEXT ARGS...: both versions give the same output, which is left in $out
same() {
    local text=$1 other
    shift
    out=$(./aimg.py "$@"); other=$(./aimg.sh "$@")
    if [ "$out" = "$other" ] && [ -n "$out" ]; then ok "$text"; else ko "$text: outputs differ"; fi
}

# --- Boot images ------------------------------------------------------------------------
same "boot.img: Python and bash agree" info "$images/boot.img"
echo "$out" | head -5
expect "boot.img: only the kernel, header version 4" "kernel .* bzImage" "$out"
same "vendor_boot.img: Python and bash agree" info "$images/vendor_boot.img"
size=$(host unpack_bootimg --boot_img vendor_boot.img --out $name/vb --format=info |
    sed -n 's/vendor ramdisk total size: //p')
expect "vendor_boot.img: the size that unpack_bootimg gives" "platform .* size +$size " "$out"
./aimg.py extract "$images/vendor_boot.img" bootconfig "$tmp/bc.py"
./aimg.sh extract "$images/vendor_boot.img" bootconfig "$tmp/bc.sh"
cat "$tmp/bc.py"
if cmp -s "$tmp/bc.py" "$tmp/bc.sh" && cmp -s "$tmp/bc.py" "$tmp/vb/bootconfig"; then
    ok "bootconfig: same bytes as unpack_bootimg"; else ko "bootconfig differs"; fi

# --- super -----------------------------------------------------------------------------
same "super.img: Python and bash agree" info "$images/super.img"
echo "$out"
expect "super.img: the checksums of the metadata are right" "checksums ok" "$out"
if [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; then
    # "name first+length" for each partition, from lpdump on the device
    reference=$(sh_root "lpdump --slot=0" | awk '/^Partition table/ { on = 1 } /^Super partition layout/ { on = 0 }
        on && $1 == "Name:" { name = $2 }
        on && $2 == ".." { print name, $6 "+" $3 + 1 }')
    ours=$(sed -n 's/^  \([a-z_]*_[ab]\) .* MiB  \([0-9].*\)/\1 \2/p' <<< "$out")
    if [ -n "$ours" ] && [ "$ours" = "$reference" ]; then ok "super.img: the extents that lpdump gives"
    else ko "super.img: lpdump gives $reference"; fi
fi
./aimg.py extract "$images/super.img" odm_a "$tmp/odm.img"
./aimg.sh extract "$images/super.img" odm_a "$tmp/odm2.img"
if cmp -s "$tmp/odm.img" "$tmp/odm2.img"; then ok "odm_a: same bytes extracted"; else ko "odm_a differs"; fi
host fsck.erofs --extract=$name/odm $name/odm.img
expect "odm_a: a file system that fsck.erofs can extract" "etc/build.prop" "$(cd "$tmp/odm" && find . -type f)"

# --- A sparse image: a small super that contains odm -------------------------------------
host lpmake --metadata-size 65536 --metadata-slots 2 --device super:16777216 --group opal:8388608 \
    --partition odm_a:readonly:"$(stat -c %s "$tmp/odm.img")":opal --image odm_a=$name/odm.img \
    --sparse --output $name/super.simg
same "sparse image: Python and bash agree" info "$tmp/super.simg"
echo "$out"
host simg2img $name/super.simg $name/super.raw
# One more sparse image, written by hand: 2 blocks filled with "opal", 1 skipped
printf '\x3a\xff\x26\xed\x01\0\0\0\x1c\0\x0c\0\0\x10\0\0\x03\0\0\0\x02\0\0\0\0\0\0\0' > "$tmp/fill.simg"
printf '\xc2\xca\0\0\x02\0\0\0\x10\0\0\0opal\xc3\xca\0\0\x01\0\0\0\x0c\0\0\0' >> "$tmp/fill.simg"
host simg2img $name/fill.simg $name/fill.raw
for image in super fill; do
    for tool in py sh; do
        ./aimg.$tool unsparse "$tmp/$image.simg" "$tmp/$image.$tool"
        if cmp -s "$tmp/$image.raw" "$tmp/$image.$tool"; then ok "aimg.$tool unsparse: $image as simg2img"
        else ko "aimg.$tool unsparse: $image differs from simg2img"; fi
    done
done

# --- Verified boot ----------------------------------------------------------------------
same "vbmeta.img: Python and bash agree" info "$images/vbmeta.img"
digest=$(host avbtool info_image --image vbmeta.img | grep -A5 "Partition Name: *vendor_boot" |
    sed -n 's/ *Digest: *\(.\{16\}\).*/\1/p')
expect "vbmeta.img: the digest that avbtool gives" "vendor_boot .* $digest" "$out"
same "the chain of trust: Python and bash agree" verify "$images/vbmeta.img"
echo "$out"
expect "every signature and hash is right" "^0 wrong, 18 ok$" \
    "$(grep -c WRONG <<< "$out") wrong, $(grep -c "ok" <<< "$out") ok"

# The same directory with one byte changed in init_boot: links, and one copy
mkdir "$tmp/bad"
for image in "$images"/{boot,vendor_boot,pvmfw,super,vbmeta*}.img; do ln -s "$image" "$tmp/bad/"; done
cp "$images/init_boot.img" "$tmp/bad/"
printf X | dd of="$tmp/bad/init_boot.img" bs=1 seek=100000 conv=notrunc status=none
same "one changed byte: Python and bash agree" verify "$tmp/bad/vbmeta.img" || true
expect "one changed byte is detected" "init_boot: hash of [0-9]* bytes WRONG" "$out"

# --- A new generic ramdisk, tried with the kernel of the device -------------------------
if [ -w /dev/kvm ] && command -v qemu-system-x86_64 > /dev/null; then
    mkdir "$tmp/files" && echo "hello from the ramdisk" > "$tmp/files/opal.txt"
    ./repack.sh "$tmp/files" "$tmp/new.img"
    expect "the kernel unpacks our archive too" "^hello from the ramdisk$" \
        "$(./try-ramdisk.sh "$tmp/new.img" "cat /opal.txt")"
else
    echo "skip the new ramdisk: no /dev/kvm or no qemu-system-x86_64"
fi
finish
