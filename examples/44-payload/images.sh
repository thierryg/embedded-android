#!/bin/bash
# images.sh - write the two versions of a very small partition, always the same bytes.
#
# Usage: images.sh DIRECTORY        old.img and new.img, 64 blocks of 4 KB each
#
# From old to new: 46 blocks stay, 8 blocks move, 2 blocks are new, 8 blocks are zeros.
set -euo pipefail
dir=$1 block=4096
# one NAME: one block of text that depends on the name
one() { { awk -v n="$1" 'BEGIN { for (i = 0; i < 400; i++) printf "%s line %d: %d\n", n, i, (i * 7919 + length(n)) % 65521 }' | head -c $block; } || true; }
# fresh NAME: one block that no compressor or patch can derive from the others
fresh() { local i; for i in $(seq 128); do echo -n "$1 $i" | sha256sum | cut -c1-64; done | xxd -r -p; }
zeros() { head -c $(($1 * block)) /dev/zero; }
{ for i in $(seq 0 55); do one "file $i"; done; zeros 8; } > "$dir/old.img"
{
    for i in $(seq 0 45); do one "file $i"; done            # same content, same place
    for i in $(seq 48 55); do one "file $i"; done           # moved: they were 2 blocks further
    for i in 1 2; do fresh "new content $i"; done           # new
    zeros 8
} > "$dir/new.img"
