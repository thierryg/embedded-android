# device/example/opal/aosp_opal.mk - the product: opal, on its own board
# One block for each partition; the generic parts come first and are never copied here.

# The first language is the default one. The variable is a list: it only comes before the
# languages of the generic makefiles if it is set before they are inherited.
PRODUCT_LOCALES := en_US fr_FR de_DE

# [snippet:layers]
# /system, identical to the GSI of a 64-bit phone or tablet
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/generic_system.mk)
PRODUCT_ENFORCE_ARTIFACT_PATH_REQUIREMENTS := relaxed

# /system_ext and /product, also generic
$(call inherit-product, $(SRC_TARGET_DIR)/product/handheld_system_ext.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/aosp_product.mk)

# /vendor: this board
$(call inherit-product, $(SRC_TARGET_DIR)/product/handheld_vendor.mk)
$(call inherit-product, $(LOCAL_PATH)/device.mk)

# What the project adds, on every board
$(call inherit-product, $(LOCAL_PATH)/opal.mk)
# [/snippet]

# [snippet:identity]
# The identity. PRODUCT_DEVICE selects the BoardConfig.mk, the others are seen by the user.
PRODUCT_NAME := aosp_opal
PRODUCT_DEVICE := opal
PRODUCT_BRAND := Example
PRODUCT_MANUFACTURER := Example
PRODUCT_MODEL := Opal
PRODUCT_CHARACTERISTICS := tablet
# [/snippet]
