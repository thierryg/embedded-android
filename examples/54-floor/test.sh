#!/bin/bash
# test.sh - boot the kernel once with the smallest user space.
cd "$(dirname "$0")" && . ../lib.sh
[ -w /dev/kvm ] && command -v qemu-system-x86_64 busybox cpio > /dev/null ||
    { echo "54-floor: SKIP, needs KVM, qemu-system-x86_64, busybox, cpio"; exit 0; }
[ -s "$AA_WORK/gki/bzImage" ] ||
    { echo "54-floor: SKIP, no kernel: run make in ../45-gki-module first"; exit 0; }
out=$(./floor.sh 1); echo "$out"
expect "the first program runs" "first program after [0-9.]+ s" "$out"
used=$(sed -n 's/.* \([0-9]*\) MB used.*/\1/p' <<<"$out")
expect "the kernel needs less than 250 MB" "yes" "$([ "$used" -lt 250 ] && echo yes)"
finish
