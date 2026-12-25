# 20-opal-hal: a HAL, from the interface to its tests

`aosp/` contains the files of a HAL for a fictional sensor, `opal`, at their places in the
source tree. The Makefile compiles the C++ service and its VTS tests with the NDK; `test.sh`
runs them on a device, in a private Binder world, so no partition changes.

| Directory or file | Contents |
|---|---|
| `aosp/vendor/example/opal/hal/aidl` | the interface, and the frozen version 1 in `aidl_api/` |
| `.../hal/default/` | the service in C++ and its `.rc` file |
| `.../hal/rust/main.rs` | the same service in Rust |
| `.../hal/vts/` | the tests that every implementation must pass |
| `.../hal/Android.bp`, `.../Android.bp`, `.../opal.mk` | the modules and the product |
| `.../vintf/` | the fragment of the manifest, and the compatibility matrix of the framework |
| `.../sepolicy/` | the policy: public and private (`system_ext`), vendor |
| `sepolicy.sh` | compiles that policy with the policy of Android, "neverallow" rules included |
| `hals.sh` | the HALs of the running device, with their processes |
| `passthrough.cpp` | loads a HAL that is a library: the gralloc mapper |

    make && make check       # on the virtual device of ../cuttlefish/cvd.sh, as root
    ./sepolicy.sh            # needs m4, flex, bison; the first run fetches 30 MB of sources
    ./sepolicy.sh -q 'allow untrusted_app hal_opal_service:service_manager find;'

Not compiled here, because they need the source tree: `main.rs`, the `Android.bp` files and
`opal.mk`. To use them, copy `aosp/vendor` into the tree, inherit `opal.mk` in the product and
include `BoardConfigOpal.mk`, then `m org.example.hardware.opal-service VtsHalOpalTargetTest`.

Expected result: `9 passed`.
