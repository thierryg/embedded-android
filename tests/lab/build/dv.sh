#!/bin/bash
# dv.sh PRODUCT VARS... : real dumpvars on a tree of makefiles
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB
T=$S/w/build/product-tree; P=$REPO
mkdir -p $T/device $T/build $T/out/.module_paths $T/out/tmp $T/out/soong; cd $T
for d in make soong blueprint release pesto; do ln -sfn $S/w/aosp/build/$d build/$d; done
for d in google generic; do ln -sfn $S/w/aosp/device/$d device/$d; done
ln -sfn $P/examples/08-products/aosp/device/example device/example
find -L device -maxdepth 4 -name AndroidProducts.mk > out/.module_paths/AndroidProducts.mk.list
echo 1766000000 > out/build_date.txt
p=$1; shift
export TMPDIR=$T/out/tmp BUILD_DATETIME_FILE=out/build_date.txt BUILD_NUMBER=example BUILD_USERNAME=user BUILD_HOSTNAME=host
export TARGET_PRODUCT=$p TARGET_BUILD_VARIANT=${VARIANT:-userdebug} CALLED_FROM_SETUP=true OUT_DIR=out DUMP_MANY_VARS="$*" LD_LIBRARY_PATH=$S/b/lib64 
$S/b/bin/ckati -f build/make/core/config.mk dump-many-vars MAKECMDGOALS=droid TARGET_RELEASE=${REL:-trunk_staging} DUMPVARS_CONFIG_SUFFIX=
