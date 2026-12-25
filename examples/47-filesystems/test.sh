#!/bin/bash
# test.sh - make small images, and check them in the virtual machine when its kernel exists.
cd "$(dirname "$0")" && . ../lib.sh
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# 24 MB that compress like programs: the libraries of the static busybox and of the compiler
mkdir "$work/dir"
cp "$(command -v busybox)" ../../examples/*/*.sh "$work/dir/"
head -c 20000000 "$(find "$AA_WORK/tools/ndk" -name 'libclang*.so*' -size +20M 2>/dev/null | head -1)" > "$work/dir/lib.so" 2>/dev/null
out=$(./images.sh "$work/dir" "$work/img")
echo "$out"
size() { sed -nE "s/^$1 +([0-9]+)\..*/\1/p" <<<"$out"; }
expect "every image was made" '^$' "$(grep -E 'FAILED|skipped' <<<"$out")"
[ "$(size erofs-lz4)" -lt "$(size erofs-plain)" ] && ok "compression saves space" || ko "erofs-lz4 is not smaller"
[ "$(size erofs-64k)" -le "$(size erofs-lz4hc)" ] && ok "larger clusters compress better" || ko "clusters"

if [ -s "$AA_WORK/fskernel/arch/x86/boot/bzImage" ] && [ -w /dev/kvm ]; then
    out=$(./bench.sh "$work/img")
    echo "$out"
    bytes=$(sed -nE 's/^ext4 .*read ([0-9]+) MB.*/\1/p' <<<"$out")
    expect "the ten images have the same content" "^10$" "$(grep -c "read $bytes MB" <<<"$out")"
    expect "each small write costs more on ext4 than on f2fs" "^yes$" "$(awk '
        /sync/ { split($0, a, ", "); split(a[2], b, " "); v[$1] = b[1] }
        END { print (v["ext4"] > v["f2fs"] && v["f2fs"] >= 4) ? "yes" : "no" }' <<<"$out")"
else
    echo "no kernel: run ./kernel.sh once (3 to 10 minutes) for the measurements"
fi
finish
