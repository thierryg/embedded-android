# device-ota.mk - the part of device.mk that updates need, for the board opal.

# [snippet:device]
PRODUCT_SHIPPING_API_LEVEL := 37
PRODUCT_USE_DYNAMIC_PARTITIONS := true

# Virtual A/B with compressed snapshots managed by snapuserd: the file to inherit for every
# device launched since Android 14. It sets the properties ro.virtual_ab.*.
$(call inherit-product, $(SRC_TARGET_DIR)/product/virtual_ab_ota/vabc_features.mk)
PRODUCT_VIRTUAL_AB_COMPRESSION_METHOD := lz4

# Boot control HAL, in Android and in recovery. The reference implementation keeps the state of
# the slots in the partition misc: the bootloader must read the same structure.
PRODUCT_PACKAGES += \
    com.android.hardware.boot \
    android.hardware.boot-service.default_recovery

# adb sideload.
PRODUCT_PACKAGES += update_engine_sideload

# Before the restart, in the new system: compile the applications; then clean /data (f2fs).
AB_OTA_POSTINSTALL_CONFIG += \
    RUN_POSTINSTALL_system=true \
    POSTINSTALL_PATH_system=system/bin/otapreopt_script \
    FILESYSTEM_TYPE_system=erofs \
    POSTINSTALL_OPTIONAL_system=true
AB_OTA_POSTINSTALL_CONFIG += \
    RUN_POSTINSTALL_vendor=true \
    POSTINSTALL_PATH_vendor=bin/checkpoint_gc \
    FILESYSTEM_TYPE_vendor=erofs \
    POSTINSTALL_OPTIONAL_vendor=true
PRODUCT_PACKAGES += checkpoint_gc

# The same table for Android and, in the ramdisk, for the first stage of init.
opal_ramdisk := $(TARGET_COPY_OUT_VENDOR_RAMDISK)/first_stage_ramdisk
PRODUCT_COPY_FILES += \
    device/example/opal/fstab.opal:$(TARGET_COPY_OUT_VENDOR)/etc/fstab.opal \
    device/example/opal/fstab.opal:$(opal_ramdisk)/fstab.opal

# The certificates that sign the packages. During a rotation, the next key is accepted too.
PRODUCT_DEFAULT_DEV_CERTIFICATE := vendor/example/keys/releasekey
PRODUCT_EXTRA_OTA_KEYS := vendor/example/keys/releasekey2

# The client: AOSP has none.
PRODUCT_PACKAGES += OpalUpdater
# [/snippet]
