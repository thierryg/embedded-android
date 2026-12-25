# device/example/opal/AndroidProducts.mk - the products of this directory, read by lunch
PRODUCT_MAKEFILES := \
    aosp_opal:$(LOCAL_DIR)/aosp_opal.mk \
    aosp_cf_opal:$(LOCAL_DIR)/aosp_cf_opal.mk

# Shown by "lunch" without argument, on the device page of Android Studio for Platform, and in CI
COMMON_LUNCH_CHOICES := \
    aosp_opal-cp4a-userdebug \
    aosp_cf_opal-cp4a-userdebug
