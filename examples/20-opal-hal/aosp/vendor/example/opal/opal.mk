# opal.mk - add the opal HAL to a product: "$(call inherit-product, vendor/example/opal/opal.mk)"
PRODUCT_PACKAGES += \
    org.example.hardware.opal-service \
    framework_compatibility_matrix.opal.xml

SYSTEM_EXT_PUBLIC_SEPOLICY_DIRS  += vendor/example/opal/sepolicy/public
SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += vendor/example/opal/sepolicy/private
