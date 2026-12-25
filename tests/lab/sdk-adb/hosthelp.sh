#!/bin/bash
# hosthelp.sh - save the help text of Cuttlefish host tools and SDK tools for images and packages
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; export AA_WORK=$S/w; P=$REPO; C=$P/examples/cuttlefish/cvd.sh; R=$P/examples/container.sh
H=$S/tmpI/hhelp; mkdir -p $H; cd $S/w/build
ls $S/w/cvd/bin > $H/cvdbin.txt; wc -l $H/cvdbin.txt
h() { n=$1; shift; timeout 60 $C host "$@" </dev/null > $H/$n.txt 2>&1; echo "$n $(wc -l < $H/$n.txt)"; }
grep -E 'avb|lp|simg|img2|mkboot|unpack|deapex|apex|aapt|sign|zipalign|e2fs|erofs|f2fs|extract|vintf|sepolicy|ota|delta|merge|boot' $H/cvdbin.txt | tr '\n' ' '
h avbtool avbtool --help; h avbinfo avbtool info_image --help; h avbver avbtool verify_image --help; h avbfoot avbtool add_hashtree_footer --help; h avbmake avbtool make_vbmeta_image --help
h mkbootimg mkbootimg --help; h unpack unpack_bootimg --help; h lpdump lpdump --help; h lpmake lpmake --help; h lpunpack lpunpack --help; h lpadd lpadd --help; h simg2img simg2img; h img2simg img2simg; h append2simg append2simg; h dex dexdump
c() { n=$1; shift; timeout 60 $R "$@" </dev/null > $H/$n.txt 2>&1; echo "c-$n $(wc -l < $H/$n.txt)"; }
c apksigner apksigner --help; c apksigner-sign apksigner sign --help; c apksigner-ver apksigner verify --help; c apksigner-rot apksigner rotate --help; c zipalign $S/w/tools/bin/zipalign; c aapt2 $S/w/tools/bin/aapt2; c aapt2dump $S/w/tools/bin/aapt2 dump -h; c aapt2link $S/w/tools/bin/aapt2 link -h; c aapt2compile $S/w/tools/bin/aapt2 compile -h; c mkbootimg-deb mkbootimg --help; c ndkstack $S/w/tools/ndk/ndk-stack --help; c ndkbuild $S/w/tools/ndk/ndk-build --help; c dexdump $S/w/tools/bin/dexdump --help; c ndkls ls $S/w/tools/ndk $S/w/tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin; c lldb $S/w/tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/lldb --help
