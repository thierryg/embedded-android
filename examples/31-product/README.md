# 31-product: the product partition of a small product

The files that turn Android into the product "opal", without a change in the sources of Android:

| File | Effect |
|:--|:--|
| `framework-overlay/` | Doze enabled, no wallpaper service, no menu on the power key |
| `settings-overlay/` | the first values of the settings: screen on for 10 minutes |
| `product/etc/permissions/` | features removed (printing, backup, widgets) and added |
| `product/etc/sysconfig/` | the kiosk is exempt from Doze |
| `product/etc/default-permissions/` | runtime permissions granted without a question |
| `../31-bootanimation` | the boot animation |
| `../31-kiosk` | the only application |
| `aosp/` | the same product as makefiles, not built here |

    make && make check       the XML files and the overlays, no device needed
    make check-product       about 5 minutes: everything, on the second virtual device

`check-product.sh` starts a new virtual device, remounts its partitions (overlayfs), copies the
files, and reboots. It creates a second user, because the default permissions and settings are
applied when a user is created. It ends with the kiosk: lock task mode, attempts to leave it, and
another reboot.

`aosp/vendor/example/opal/product` was checked with `bpfmt` only. To use it, copy next to its
`Android.bp` the directories `framework-overlay`, `settings-overlay`, `product`, the example
`31-kiosk` as `kiosk`, and `bootanimation.zip`.
