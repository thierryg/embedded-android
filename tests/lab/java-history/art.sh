#!/bin/bash
# art.sh - print OAT, image, VDEX, profile and DEX format versions for each Android release of ART
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
G=$LAB/hist/get.sh
for t in android-4.4_r1 android-5.0.0_r1 android-6.0.0_r1 android-7.0.0_r1 android-8.0.0_r1 android-8.1.0_r1 android-9.0.0_r1 android-10.0.0_r1 android-11.0.0_r1 android-12.0.0_r1 android-13.0.0_r1 android-14.0.0_r1 android-15.0.0_r1 android-16.0.0_r1; do
 echo "== $t"
 for f in runtime/oat.cc runtime/oat.h runtime/oat/oat.cc runtime/oat/oat.h; do x=$($G art $t $f 2>/dev/null) && grep -hE "kOatVersion *\[|kOatVersion\{|kOatVersion *\{|kOatVersion = " -A1 "$x" | tr -d '\n' | cut -c1-200 && echo; done
 for f in runtime/image.cc runtime/oat/image.cc; do x=$($G art $t $f 2>/dev/null) && grep -hE "kImageVersion\[" -A1 "$x" | tr -d '\n'| cut -c1-200 && echo; done
 for f in runtime/vdex_file.h; do x=$($G art $t $f 2>/dev/null) && grep -hE "Version\[\] = " -A2 "$x" | cut -c1-160; done
 for f in runtime/jit/offline_profiling_info.cc runtime/jit/profile_compilation_info.cc libprofile/profile/profile_compilation_info.cc; do x=$($G art $t $f 2>/dev/null) && grep -hE "kProfileVersion|kProfileMagic\[|kProfileVersion.*\[\]" "$x" | head -4 | cut -c1-160; done
 for f in runtime/dex_file.cc runtime/standard_dex_file.cc runtime/dex/standard_dex_file.cc libdexfile/dex/standard_dex_file.cc; do x=$($G art $t $f 2>/dev/null) && grep -hE "\{'0', *'[34]', '" "$x" | tr -d '\n' && echo; done
 for f in runtime/dex/compact_dex_file.h libdexfile/dex/compact_dex_file.h libdexfile/dex/compact_dex_file.cc; do x=$($G art $t $f 2>/dev/null) && grep -hE "kDexMagic|'0', '0', '" "$x" | head -3; done
 sleep 1
done
