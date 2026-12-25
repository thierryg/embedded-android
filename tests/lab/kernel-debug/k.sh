#!/bin/bash
# k.sh - make with the Clang of the NDK, in the tree for external modules.
# Used by: ch. 45 and 46.
# make wrapper for the module build tree
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
N=$(realpath $LAB/w/tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin)
exec make ARCH=x86_64 LLVM=$N/ LLVM_IAS=1 HOSTCC=gcc HOSTCXX=g++ HOSTLD=ld HOSTAR=ar KBUILD_BUILD_USER=x KBUILD_BUILD_HOST=x "$@"
