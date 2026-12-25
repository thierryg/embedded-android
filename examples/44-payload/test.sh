#!/bin/bash
# test.sh - both versions of the tool read, check and apply two real payloads. No device needed.
cd "$(dirname "$0")" && . ../lib.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
./images.sh "$tmp"

# both NAME ARGS...: run the two versions, check that they agree, keep the result in $out
both() {
    local name=$1; shift
    out=$(./payload.py "$@" 2>&1)
    if [ "$out" = "$(./payload.sh "$@" 2>&1)" ]; then ok "payload.py and payload.sh agree: $name"
    else ko "payload.py and payload.sh differ: $name"; fi
}
both "full payload" info samples/full.bin
echo "$out"
expect "the full payload does not depend on a source" "^type +full" "$out"
both "incremental payload" info samples/incremental.bin
echo "$out"
expect "the incremental payload names its source" "opal.* $(sha256sum "$tmp/old.img" | cut -c1-16)" "$out"
full=$(stat -c %s samples/full.bin) incremental=$(stat -c %s samples/incremental.bin)
expect "the incremental payload is smaller ($incremental bytes, not $full)" 1 $((incremental < full))
both "operations" ops samples/incremental.bin opal
echo "$out"
expect "moved blocks are copied from the old partition" "SOURCE_COPY .*from 0\+46 48\+8" "$out"
both "classification of the blocks" diff "$tmp/old.img" "$tmp/new.img"
echo "$out"
expect "2 blocks of 64 are new" "^new +2 blocks" "$out"

for tool in py sh; do
    ./payload.$tool apply samples/full.bin opal "$tmp/a.img" >/dev/null
    cmp -s "$tmp/a.img" "$tmp/new.img" && ok "$tool: full payload applied" || ko "$tool: full payload"
    ./payload.$tool apply samples/incremental.bin opal "$tmp/b.img" "$tmp/old.img" >/dev/null
    cmp -s "$tmp/b.img" "$tmp/new.img" && ok "$tool: incremental payload applied" || ko "$tool: incremental payload"
done
# An incremental payload on another build: one byte of the source has changed.
cp "$tmp/old.img" "$tmp/other.img"
printf X | dd of="$tmp/other.img" bs=1 seek=5000 conv=notrunc status=none
both "wrong source" apply samples/incremental.bin opal "$tmp/c.img" "$tmp/other.img"
echo "$out"
expect "it is refused by the hash of the source blocks" "wrong source" "$out"
# A damaged download: one byte of the data has changed.
cp samples/full.bin "$tmp/bad.bin"
printf X | dd of="$tmp/bad.bin" bs=1 seek=$((full - 100)) conv=notrunc status=none
both "damaged payload" apply "$tmp/bad.bin" opal "$tmp/d.img"
expect "it is refused by the hash of the operation" "hash of the data is wrong" "$out"
# In a package, payload.bin is stored without compression: the tool reads it in place.
(cd "$tmp" && cp "$OLDPWD/samples/full.bin" payload.bin && echo ota > metadata &&
    zip -q -0 ota.zip metadata payload.bin)
both "payload inside a package" info "$tmp/ota.zip"
expect "found in the archive" "^format +CrAU version 2" "$out"
finish
