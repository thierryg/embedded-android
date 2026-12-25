#!/bin/bash
# test.sh - load the products with the true product configuration, then try the overlay
cd "$(dirname "$0")" && . ../lib.sh
soong=../07-androidbp/check/run.sh

# --- The makefiles, checked by ckati and the makefiles of build/make -------------------
if [ -x "$AA_WORK/build/product-tree/out/release-config" ]; then
    vars=$(check/config.sh aosp_opal TARGET_DEVICE TARGET_ARCH BUILD_ID PRODUCT_LOCALES \
        PRODUCT_PACKAGES PRODUCT_COPY_FILES PRODUCT_VENDOR_PROPERTIES AB_OTA_PARTITIONS)
    echo "$vars" | cut -c1-90
    expect "aosp_opal selects BoardConfig.mk" "TARGET_DEVICE='opal'" "$vars"
    expect "the build ID is that of the release" "BUILD_ID='CP4A" "$vars"
    expect "the first language is ours" "LOCALES='en_US fr_FR de_DE" "$vars"
    expect "the daemon is a package" "PACKAGES='.* opald " "$vars"
    expect "init receives its fstab" "fstab.opal:vendor/etc/fstab.opal" "$vars"
    expect "?= gives way to an earlier value" "ro.zygote=zygote64.* ro.zygote\?=zygote32" "$vars"
    expect "the generic part is inherited, not copied" "generic_system.mk" \
        "$(check/config.sh --makefiles aosp_opal)"
    expect "the same product exists on Cuttlefish" "TARGET_DEVICE='vsoc_x86_64_only'" \
        "$(check/config.sh aosp_cf_opal TARGET_DEVICE)"

    # The same makefiles with one mistake: FILE, sed script, expected message
    mistake() {
        local copy=$AA_WORK/build/opal-mistake
        rm -rf "$copy" && mkdir -p "$copy" && cp -r aosp/device/example/opal "$copy/"
        sed -i "$2" "$copy/opal/$1"
        expect "refused: $4" "$3" "$(OPAL_DEVICE=$copy check/config.sh aosp_opal TARGET_DEVICE 2>&1)"
        rm -rf "$copy"
    }
    mistake aosp_opal.mk 's/^PRODUCT_DEVICE := opal/PRODUCT_DEVICE := opla/' \
        "No config file found for TARGET_DEVICE opla" "a device without BoardConfig.mk"
    mistake BoardConfig.mk '/^BOARD_OPAL_DYNAMIC_SIZE/d' \
        "BOARD_OPAL_DYNAMIC_SIZE must not be empty" "a group of partitions without a size"
    mistake AndroidProducts.mk 's/cp4a-userdebug/cp4a-debug/' \
        "invalid variant in COMMON_LUNCH_CHOICES" "an unknown variant"
    expect "the overlay of the device is known to Soong" "product/overlay/OpalFrameworkOverlay.apk" \
        "$(OPAL_TREE=$PWD/aosp $soong)"
else
    echo "skip the makefiles: call check/config.sh --fetch"
fi

# --- The overlay, on the device --------------------------------------------------------
need_device
target=org.example.opal.panel
overlay=$target.garnet

# Print the value of a resource of the target as an application would read it
value() { sh_user "cmd overlay lookup --user 0 $target $target:$1"; }

install_apk bin/panel.apk > /dev/null
install_apk bin/garnet.apk > /dev/null
expect "before: the value of the application" "ff00aa55" "$(value color/default_led)"
sh_user "cmd overlay enable --user 0 $overlay"
sleep 1
sh_user "cmd overlay list --user 0 $target"
for r in string/title color/default_led integer/led_count string/server; do
    echo "$r = $(value $r)"
done
expect "after: the value of the overlay" "ffaa0022" "$(value color/default_led)"
expect "policy product|vendor refuses an installed overlay" "^1$" "$(value integer/led_count)"
expect "a resource that is not overlayable keeps its value" "opal.example.org" "$(value string/server)"
expect "idmap2 says why" "target resource has no overlayable declaration" \
    "$(sh_user "cmd overlay dump $overlay")"
sh_user "cmd overlay disable --user 0 $overlay"
sleep 1
expect "disabled: the first value is back" "ff00aa55" "$(value color/default_led)"

adb uninstall $overlay > /dev/null
adb uninstall $target > /dev/null
sh_user "rm -f $T/panel.apk $T/garnet.apk"
finish
