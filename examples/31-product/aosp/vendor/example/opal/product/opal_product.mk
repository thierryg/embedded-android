# opal_product.mk - the content of the product partition of opal. In the makefile of the product:
#   $(call inherit-product, vendor/example/opal/product/opal_product.mk)

# Modules of Android.bp. OpalKiosk replaces the launcher ("overrides").
PRODUCT_PACKAGES += \
    OpalFrameworkOverlay \
    OpalSettingsOverlay \
    OpalKiosk \
    opal-product-features \
    opal-product-sysconfig \
    opal-product-permissions

# The boot animation is a file, not a module.
PRODUCT_COPY_FILES += \
    vendor/example/opal/product/bootanimation.zip:$(TARGET_COPY_OUT_PRODUCT)/media/bootanimation.zip

# First language of the list: the default one. Fewer languages also make a smaller image.
PRODUCT_LOCALES := fr_FR en_US de_DE

# Properties of /product/etc/build.prop.
PRODUCT_PRODUCT_PROPERTIES += \
    persist.sys.timezone=Europe/Paris \
    ro.config.ringtone=opal.ogg

# Fail when a file of this product goes outside the partitions that it owns.
PRODUCT_ENFORCE_ARTIFACT_PATH_REQUIREMENTS := true
