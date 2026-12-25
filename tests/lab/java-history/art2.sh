#!/bin/bash
# art2.sh - print missing ART and Dalvik format versions, and fetch old Dalvik documentation files
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
G=$LAB/hist/get.sh
for t in android-11.0.0_r1 android-12.0.0_r1; do for f in libprofile/profile_compilation_info.cc profman/profile_compilation_info.cc libartbase/profile/profile_compilation_info.cc libprofile/profile/profile_compilation_info.cc; do x=$($G art $t $f 2>/dev/null) && { echo "$t $f"; grep -hE "kProfileVersion.*\[\] *= " "$x"; }; done; done
x=$($G art android-13.0.0_r1 runtime/image.cc) ; echo $x; grep -A2 -E "kImageVersion" $x | head -5
x=$($G art android-15.0.0_r1 runtime/vdex_file.h); echo "$x"; grep -n "kVdexVersion" $x
for t in android-17.0.0_r1; do for f in runtime/oat/oat.h runtime/oat/image.cc runtime/vdex_file.h libdexfile/dex/compact_dex_file.h libprofile/profile/profile_compilation_info.cc libdexfile/dex/standard_dex_file.cc; do x=$($G art $t $f) && { echo "$t $f"; grep -hE "kOatVersion\{|kImageVersion\[\] =|kVdexVersion\[\] =|kProfileVersion.*\[\] =|\{'0', '4'|kDexMagicVersion" "$x"; }; done; done
for t in android-1.6_r1 android-2.2_r1 android-2.3_r1 android-4.0.1_r1 android-4.4_r1; do for f in libdex/DexFile.h; do x=$($G dalvik $t $f) && { echo "$t $f"; grep -E "define DEX_(OPT_)?MAGIC|define DEX_MAGIC_VERS|DEX_OPT_MAGIC_VERS|DEX_MAGIC_VERS_API" $x; }; done; done
for t in android-2.2_r1 android-4.4_r1; do for f in docs/dexopt.html docs/dalvik-bytecode.html docs/dex-format.html docs/embedded-vm-control.html docs/porting-guide.html; do $G dalvik $t $f; done; done
