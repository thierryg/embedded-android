# 52-product-test: the acceptance tests of a product, and a nightly job

* `OpalProductTest.cpp`: tests of decisions (type of build, keys, SELinux, services, free space), with the
  GoogleTest of the NDK.
* `OpalProductTest.config`: the same program as a module of Trade Federation.
* `night.sh`: boots a second virtual device, runs the module and some CTS modules, applies the waivers of
  `data/waivers.txt`, saves the logs if the image is bad.
* `aosp/`: `Android.bp` and `TEST_MAPPING`, for the source tree. They were not compiled here.

      make
      make check
      ./night.sh CtsGestureTestCases       # after: ../52-cts/cts.sh fetch
                                           #        ../52-cts/cts.sh get CtsGestureTestCases

Two tests fail on purpose on a virtual device: it is a `userdebug` build, signed with public keys. The
test of `org.example.opal.IOpal/default` fails until you add the HAL of `../20-opal-hal` to the image.

Expected result: `7 passed`.
