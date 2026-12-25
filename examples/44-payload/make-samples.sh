#!/bin/bash
# make-samples.sh - generate samples/full.bin and samples/incremental.bin with delta_generator.
#
# Usage: make-samples.sh OTATOOLS       the unpacked otatools.zip of a build (it is an artifact of
#                                       ci.android.com, or "m otatools-package" in the tree)
#
# The samples are in the repository: this script documents how they were made. The two packages
# lead to the same new.img; only the incremental one receives the old image.
set -euo pipefail
cd "$(dirname "$0")"
tools=$1
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
./images.sh "$tmp"
common=(-major_version=2 -partition_names=opal -new_partitions="$tmp/new.img" -max_timestamp=1796500000
        -security_patch_level=2026-12-05 -enable_zucchini=false -enable_puffdiff=false)
mkdir -p samples
"$tools/bin/delta_generator" "${common[@]}" -out_file=samples/full.bin
"$tools/bin/delta_generator" "${common[@]}" -old_partitions="$tmp/old.img" -minor_version=9 \
    -out_file=samples/incremental.bin
ls -l samples
