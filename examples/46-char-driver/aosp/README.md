# The opal driver in a product

These files belong to an Android source tree. They were checked against the documentation and the
sources of AOSP 17, not compiled for the book.

| File | Destination |
|---|---|
| `BUILD.bazel` | next to `opal.c`, in a kernel tree or in a DDK workspace |
| `ueventd.opal.rc` | copied by the product to `/vendor/etc/ueventd.rc` |
| `sepolicy/` | a directory of `BOARD_VENDOR_SEPOLICY_DIRS` |

The module goes to `vendor_dlkm`: `BOARD_VENDOR_KERNEL_MODULES += .../opal.ko`. The domain
`hal_opal_default` belongs to the HAL of the device.
