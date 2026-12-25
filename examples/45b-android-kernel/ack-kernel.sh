#!/bin/bash
# ack-kernel.sh - build a small kernel from the sources of the Android common kernel.
#
# The GKI exports only the vendor hooks of its symbol lists. To try the others, a kernel of our own
# is needed: same sources, same commit as the device, small configuration, the Clang of the NDK,
# no Bazel.
# 260 MB to download, 1.4 GB in $AA_WORK, 3 to 10 minutes.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$here/../env.sh"
COMMIT=7db742ad9d16a7d148b90d8d776f0dcf046bd2c0      # android17-6.18, see uname -r of the device
src=$AA_WORK/src/ack-${COMMIT:0:12} out=$AA_WORK/ackkernel
[ -s "$out/arch/x86/boot/bzImage" ] && [ -f "$src/Makefile" ] && exit   # a module needs both
if [ ! -f "$src/Makefile" ]; then
    mkdir -p "$src.part"
    curl -fsSL --retry 3 --retry-delay 30 \
        "https://android.googlesource.com/kernel/common/+archive/$COMMIT.tar.gz" |
        tar -xz -C "$src.part" --exclude=Documentation --exclude=gki
    mkdir "$src.part/Documentation"
    : > "$src.part/Documentation/Kconfig"        # included by the main Kconfig
    mv "$src.part" "$src"
fi
[ -d "$AA_WORK/tools/ndk" ] || "$here/../toolchain.sh"
mkdir -p "$out"
cd "$src"
clang=$AA_WORK/tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/
make() { command make -s O="$out" LLVM="$clang" \
    HOSTCC=gcc HOSTCXX=g++ HOSTLD=ld HOSTAR=ar "$@"; }
make tinyconfig
KCONFIG_CONFIG=$out/.config scripts/kconfig/merge_config.sh -m -O "$out" "$out/.config" \
    "$here/ack.config" >/dev/null
make olddefconfig
grep '^CONFIG' "$here/ack.config" | grep -vxFf "$out/.config" &&
    { echo "ack-kernel.sh: options refused" >&2; exit 1; }
make -j"${JOBS:-4}" bzImage modules
