#!/bin/bash
# kernel.sh - build the small kernel of bench.sh in $AA_WORK/fskernel (2 to 10 minutes).
# The kernel of Android has neither SquashFS nor raw flash, so it cannot be used here.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$here/../env.sh"
version=7.3.11
src=$AA_WORK/src/linux-$version out=$AA_WORK/fskernel
[ -s "$out/arch/x86/boot/bzImage" ] && exit
if [ ! -f "$src/Makefile" ]; then
    mkdir -p "$AA_WORK/src"
    curl -fsSL "https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-$version.tar.xz" | tar -xJ -C "$AA_WORK/src"
fi
mkdir -p "$out"
cd "$src"
make -s O="$out" tinyconfig
KCONFIG_CONFIG=$out/.config scripts/kconfig/merge_config.sh -m -O "$out" "$out/.config" "$here/kernel.config" >/dev/null
make -s O="$out" olddefconfig
grep '^CONFIG' "$here/kernel.config" | grep -vxFf "$out/.config" && { echo "kernel.sh: options refused" >&2; exit 1; }
nice make -s O="$out" -j"${JOBS:-4}" bzImage modules
