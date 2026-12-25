#!/bin/bash
# rb.sh - does verify_image compare the rollback indexes of a chain? (exercise 2 of chapter 42)
# Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
: "${REPO:?}" "${AA_WORK:?}"

P=$REPO
avb() { $P/examples/cuttlefish/cvd.sh host avbtool "$@" 2>&1; }
cd $AA_WORK/cvd && mkdir -p avb-rb && L=avb-lab R=avb-rb
head -c 1000000 $L/boot.img > $R/boot.img
avb add_hash_footer --image $R/boot.img --partition_name boot --partition_size 2097152 --algorithm SHA256_RSA2048 --key $L/boot.pem --rollback_index 1
avb make_vbmeta_image --output $R/vbmeta.img --padding_size 4096 --algorithm SHA256_RSA2048 --key $L/product.pem --rollback_index 1764547200 --chain_partition boot:1:$L/boot.avbpubkey
avb verify_image --image $R/vbmeta.img --key $L/product.pem --expected_chain_partition boot:1:$L/boot.avbpubkey; echo "exit $?"
avb verify_image --image $R/boot.img --key $L/boot.pem; echo "exit $?"
rm $R/boot.img $R/vbmeta.img; rmdir $R
