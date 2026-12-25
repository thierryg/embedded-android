#!/bin/bash
# avb-lab.sh - Verified Boot by hand: keys, signatures, a chain, a damaged byte, another key.
#
# Usage: avb-lab.sh        everything is in $AA_WORK/avb, nothing touches a device
#
# The product has two partitions: boot (hash, chained, its own key) and system (hash tree).
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../env.sh"
avbtool() { "$here/../cuttlefish/cvd.sh" host avbtool "$@" 2>&1; }
# The container sees $AA_WORK/cvd as its current directory: the paths are relative to it.
lab=avb-lab
mkdir -p "$AA_WORK/cvd/$lab" && cd "$AA_WORK/cvd" || exit 1
step() { printf '\n== %s\n' "$1"; }

step "two keys: the key of the product stays in a safe, the key of boot goes to the kernel team"
# [snippet:keys]
for key in product boot intruder; do
    [ -f $lab/$key.pem ] || openssl genpkey -quiet -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out $lab/$key.pem
    avbtool extract_public_key --key $lab/$key.pem --output $lab/$key.avbpubkey
    echo "$key.avbpubkey: $(stat -c %s $lab/$key.avbpubkey) bytes, sha1 $(sha1sum < $lab/$key.avbpubkey | cut -c1-12)"
done
# [/snippet]

step "sign: a hash for boot, a hash tree for system"
# [snippet:sign]
head -c 1000000 /dev/urandom > $lab/boot.img
head -c 4194304 /dev/urandom > $lab/system.img
avbtool add_hash_footer --image $lab/boot.img --partition_name boot --partition_size 2097152 \
    --algorithm SHA256_RSA2048 --key $lab/boot.pem --rollback_index 1764547200
avbtool add_hashtree_footer --image $lab/system.img --partition_name system \
    --partition_size 8388608 --hash_algorithm sha256 --do_not_generate_fec
avbtool make_vbmeta_image --output $lab/vbmeta.img --padding_size 4096 \
    --algorithm SHA256_RSA2048 --key $lab/product.pem --rollback_index 1764547200 \
    --include_descriptors_from_image $lab/system.img \
    --chain_partition boot:1:$lab/boot.avbpubkey
# [/snippet]
stat -c '%s %n' $lab/*.img
avbtool info_image --image $lab/vbmeta.img

# [snippet:verify]
# verify: what the bootloader does. It contains only the public key of the product: the key of boot
# comes from the descriptor in vbmeta, that the first signature protects.
verify() {
    avbtool verify_image --image $lab/vbmeta.img --key $lab/product.pem \
        --expected_chain_partition boot:1:$lab/boot.avbpubkey | show
    avbtool verify_image --image $lab/boot.img --key $lab/boot.pem | show
}
# [/snippet]
show() { sed "s|[^ ]*$lab/||g; s|^/.*/||" | grep -v '^Verifying'; }
step "verify"
verify

step "one byte of boot changes"
cp $lab/boot.img $lab/boot.good; cp $lab/system.img $lab/system.good
printf 'X' | dd of=$lab/boot.img bs=1 seek=500000 conv=notrunc status=none
verify
mv $lab/boot.good $lab/boot.img
step "one byte of system changes"
printf 'X' | dd of=$lab/system.img bs=1 seek=2000000 conv=notrunc status=none
verify
mv $lab/system.good $lab/system.img

step "somebody signs boot again, with another key"
# [snippet:intruder]
avbtool erase_footer --image $lab/boot.img
avbtool add_hash_footer --image $lab/boot.img --partition_name boot --partition_size 2097152 \
    --algorithm SHA256_RSA2048 --key $lab/intruder.pem --rollback_index 1764547200
verify
# [/snippet]
step "the right key again"
avbtool erase_footer --image $lab/boot.img
avbtool add_hash_footer --image $lab/boot.img --partition_name boot --partition_size 2097152 \
    --algorithm SHA256_RSA2048 --key $lab/boot.pem --rollback_index 1764547200
verify
echo "digest: $(avbtool calculate_vbmeta_digest --image $lab/vbmeta.img)"
