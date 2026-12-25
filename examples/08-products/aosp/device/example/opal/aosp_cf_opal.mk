# device/example/opal/aosp_cf_opal.mk - the same product on the virtual device Cuttlefish
#
# The applications, the framework changes, and most of the services can be developed and
# tested in CI before the board exists.
$(call inherit-product, device/google/cuttlefish/vsoc_x86_64_only/phone/aosp_cf.mk)
$(call inherit-product, $(LOCAL_PATH)/opal.mk)

PRODUCT_NAME := aosp_cf_opal
PRODUCT_DEVICE := vsoc_x86_64_only
PRODUCT_BRAND := Example
PRODUCT_MANUFACTURER := Example
PRODUCT_MODEL := Opal on Cuttlefish

# No LED on this device: opald simulates the bus.
$(call soong_config_set,opal,bus,none)
