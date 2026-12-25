#!/bin/bash
# t35e.sh - test long exposure, unreleased images and two concurrent camera clients with modified burst builds
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/35-camera-burst; . ../lib.sh
CC="$AA_WORK/tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/clang --target=x86_64-linux-android35 -O1 -lcamera2ndk -lmediandk -ldl"
sed 's/1000000LL << (i % 5)/50000000LL/' burst.c > $AA_WORK/build/b3.c; $CC -o $AA_WORK/build/b3 $AA_WORK/build/b3.c
sed 's/^    AImage_delete(image);$//' burst.c > $AA_WORK/build/b2.c; $CC -o $AA_WORK/build/b2 $AA_WORK/build/b2.c
push $AA_WORK/build/b3; push $AA_WORK/build/b2; push bin/burst
echo "== 50 ms"; sh_user "$T/b3 -n 4" | tail -5
echo "== leak"; sh_user "timeout 25 $T/b2 -n 20" | tail -21
echo "== two"; (adb shell "$T/burst -n 32; echo first \$?" 2>&1 | tail -4) & sleep 0.9; adb shell "$T/burst -n 4; echo second \$?" 2>&1 | tail -4; wait
sh_root 'dumpsys media.camera | sed -n "/events log/,/dynamic info/p" | head -8'
sh_user "rm $T/b2 $T/b3 $T/burst"
