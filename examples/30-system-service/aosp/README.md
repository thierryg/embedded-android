# The opal service in the tree of AOSP

**This directory was not built here**: a build of Android needs a complete tree. What was checked:
the two patches apply to the sources of build 17174557 (Android 17 QPR2), `aidl` and `javac` accept
the new classes, `bpfmt` accepts `Android.bp`, and the same files run in `system_server` when they
are installed by hand (`make check-system` in the parent directory).

* `vendor/example/opal/service/`: **the way for a product**. The service is outside the framework, in the
  partition `system_ext`; a new version of Android does not conflict with it. Copy into it the
  directories `aidl`, `framework`, `service` (without `stubs`), `resources`, `overlay`, `demo` and
  `etc` of the example, then add to the product:

      $(call inherit-product, vendor/example/opal/service/opal-service.mk)

* `0001-opal-framework.patch` and `0002-opal-sepolicy.patch`: **the way of AOSP itself**. The manager
  becomes a system API (`Context.OPAL_SERVICE`), the permission belongs to the platform, and
  `SystemServer` starts the service by name. After the first one, `m update-api` must leave
  `core/api/system-current.txt` as the patch wrote it. A product that takes this way repeats the
  merge at each release.

`service/hal/OpalHal.java` shows how the service reaches the HAL of `examples/20-opal-hal`, which
installs its files in `vendor/example/opal/hal/` and `vendor/example/opal/sepolicy/`: the two
examples can be copied into the same tree. The service of this example keeps its simulated device.
