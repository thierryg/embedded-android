#!/bin/bash
# dc.sh - dump the product configuration variables of an AOSP tree with ckati and dumpconfig.mk
cd $1; export TMPDIR=$1/out/tmp OUT_DIR=out CALLED_FROM_SETUP=true BUILD_DATETIME_FILE=out/build_date.txt BUILD_NUMBER=e BUILD_USERNAME=u BUILD_HOSTNAME=h TARGET_PRODUCT=$2 TARGET_BUILD_VARIANT=userdebug LD_LIBRARY_PATH=$AA_WORK/tools/kati/lib64
$AA_WORK/tools/kati/bin/ckati -f build/make/core/dumpconfig.mk TARGET_RELEASE=cp4a DUMPVARS_CONFIG_SUFFIX= DUMPCONFIG_FILE=out/config.csv
