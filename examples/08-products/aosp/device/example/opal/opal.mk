# device/example/opal/opal.mk - what makes a product an opal, whatever the board

# The modules of vendor/example/opal (examples/07-androidbp)
PRODUCT_PACKAGES += \
    opald \
    opalctl \
    org.example.opal.client \
    OpalSettings \
    OpalSettingsOverlay \
    OpalFrameworkOverlay

# A misspelled name is an error. Without this line, it is ignored in silence.
$(call enforce-product-packages-exist,)

# Only in userdebug and eng builds, and only in eng builds
PRODUCT_PACKAGES_DEBUG += opal-report
PRODUCT_PACKAGES_ENG += libopal_test

# Properties, by partition. "?=" gives a default value that another makefile may replace.
PRODUCT_VENDOR_PROPERTIES += \
    ro.vendor.opal.leds?=1
PRODUCT_PRODUCT_PROPERTIES += \
    ro.opal.support_url=https://opal.example.org

# Features that applications query with PackageManager.hasSystemFeature()
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/config/org.example.opal.led.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/permissions/org.example.opal.led.xml
