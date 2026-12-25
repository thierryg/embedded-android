#!/bin/bash
# test.sh - run the laboratory, then compare the digest of the images with the running device.
cd "$(dirname "$0")" && . ../lib.sh
[ -d "$AA_WORK/cvd" ] || { echo "42-avb: SKIP, no images (examples/cuttlefish/cvd.sh fetch)"; exit 0; }
need_device     # avbtool runs in the container of the device

lab=$(./avb-lab.sh)
# part TITLE: the lines of one step
part() { awk -v title="== $1" 'index($0, "==") == 1 { on = index($0, title) == 1 } on' <<<"$lab"; }
expect "the signed product is valid" "boot: Successfully verified sha256 hash" "$(part 'verify')"
expect "a byte of boot breaks its hash" "sha256 digest of .* does not match" "$(part 'one byte of boot')"
expect "a byte of system breaks its tree" "hashtree of .* does not match" "$(part 'one byte of system')"
expect "another key is not accepted for boot" "key does not match" "$(part 'somebody')"
expect "the right key repairs it" "boot: Successfully verified sha256 hash" "$(part 'the right key')"

digest=$(python3 vbmeta-digest.py "$AA_WORK/cvd")
[ "$digest" = "$(./vbmeta-digest.sh "$AA_WORK/cvd")" ] && ok "Python and bash give the same digest" || ko "different digests"
expect "avbtool agrees" "^$(tail -1 <<<"$(./vbmeta-digest.py "$AA_WORK/cvd/avb-lab")")$" "$(sed -n 's/^digest: //p' <<<"$lab")"
expect "it is the digest that the bootloader gave to Android" "^$(tail -1 <<<"$digest")$" \
    "$(sh_user getprop ro.boot.vbmeta.digest)"
rm -r "$AA_WORK/cvd/avb-lab"
finish
