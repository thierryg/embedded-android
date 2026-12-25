# 08-products: a device and a product, checked by the true product configuration

| Path | Content |
|---|---|
| `aosp/device/example/opal/` | the makefiles, the board files, and an overlay of the framework, for an arm64 board |
| `aosp/device/example/opal/aosp_cf_opal.mk` | the same product on the virtual device Cuttlefish |
| `check/config.sh` | runs `ckati` and `build/make` of Android 17 QPR2 on these makefiles, as `lunch` does |
| `rro/panel`, `rro/garnet` | a package with overlayable resources, and an overlay for it |

    check/config.sh --fetch                          # once: makefiles, ckati (and Soong, see 07-androidbp)
    check/config.sh aosp_opal PRODUCT_LOCALES BOARD_SUPER_PARTITION_SIZE
    check/config.sh --makefiles aosp_opal            # the tree of inherited makefiles
    VARIANT=user check/config.sh aosp_opal PRODUCT_PACKAGES
    make check

**The product was not built**: no complete tree is available here, and the board does not exist. What was
checked: the product and board makefiles are accepted by the makefiles of the build system itself, with the
values that they should have, and three deliberate mistakes are refused. The overlay in `Android.bp` is
analyzed by Soong. The kernel modules, the device tree, and the project `vendor/example/opal`
(`../07-androidbp`) are named but not needed at this stage. Names in `PRODUCT_PACKAGES` are only
verified in a real build.

The two packages of `rro` are built with `aapt2`, installed on the running device, and removed at the end.
The test enables the overlay with `cmd overlay`, reads the resources, and disables it.

Tested on Cuttlefish, Android 17 (API 37.2): 18 checks passed. Without a device, only the makefiles are checked.
