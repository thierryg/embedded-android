#!/bin/bash
# t34c.sh - build a debug copy of clip.c that prints input format, buffer size and stride
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/34-mediacodec; . ../lib.sh
sed 's|check(AMediaCodec_start(codec), "start");|f = AMediaCodec_getInputFormat(codec); printf("in %s\\n", AMediaFormat_toString(f)); check(AMediaCodec_start(codec), "start");|; s|uint8_t \*data = AMediaCodec_getInputBuffer(codec, i, &size);|&printf("size %zu stride %d slice %d\\n", size, stride, slice);fflush(stdout);|' clip.c > $AA_WORK/build/clipdbg.c
$AA_WORK/tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/clang --target=x86_64-linux-android35 -O1 -o $AA_WORK/build/clipdbg $AA_WORK/build/clipdbg.c -lmediandk -lm
push $AA_WORK/build/clipdbg
adb shell "timeout 10 $T/clipdbg -n 3 $T/clip.mp4; echo status \$?" 2>&1 | head -20
sh_user "rm $T/clipdbg"
