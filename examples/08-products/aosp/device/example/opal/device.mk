# device/example/opal/device.mk - the vendor side of the board

# [snippet:core]
# The Android version with which the device is launched. It never changes in the life of the
# device: tests and compatibility rules (VTS, VINTF) depend on it.
PRODUCT_SHIPPING_API_LEVEL := 37

# Partitions in super, updates in the background with compressed snapshots
PRODUCT_USE_DYNAMIC_PARTITIONS := true
$(call inherit-product, $(SRC_TARGET_DIR)/product/virtual_ab_ota/vabc_features.mk)
PRODUCT_VIRTUAL_AB_COMPRESSION_METHOD := lz4

# Generic ramdisk (init_boot), and storage emulated on /data
$(call inherit-product, $(SRC_TARGET_DIR)/product/generic_ramdisk.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/emulated_storage.mk)
$(call inherit-product, frameworks/native/build/phone-xhdpi-2048-dalvik-heap.mk)

PRODUCT_CHECK_PREBUILT_MAX_PAGE_SIZE := true # every library must accept 16 KiB pages
# [/snippet]

# [snippet:files]
# The files that init needs: the table of partitions, the services, the nodes in /dev.
# fstab is needed twice: in the first stage from the vendor ramdisk, and later from /vendor.
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/config/fstab.opal:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/first_stage_ramdisk/fstab.opal \
    $(LOCAL_PATH)/config/fstab.opal:$(TARGET_COPY_OUT_VENDOR)/etc/fstab.opal \
    $(LOCAL_PATH)/config/init.opal.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/init.opal.rc \
    $(LOCAL_PATH)/config/ueventd.rc:$(TARGET_COPY_OUT_VENDOR)/etc/ueventd.rc \
    frameworks/native/data/etc/handheld_core_hardware.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/handheld_core_hardware.xml
# [/snippet]

# [snippet:hals]
# HALs. During the bring-up of a board, the example implementations of AOSP replace the
# drivers that are not ready; each one is then replaced by that of the hardware.
PRODUCT_PACKAGES += \
    com.android.hardware.boot \
    com.android.hardware.gatekeeper.nonsecure \
    com.android.hardware.keymint.rust_nonsecure \
    com.android.hardware.memtrack \
    com.android.hardware.power \
    com.android.hardware.thermal \
    com.android.hardware.usb
DEVICE_MANIFEST_FILE += $(LOCAL_PATH)/config/manifest.xml
# [/snippet]

# Updates: the engine, its verification at boot, and the fastboot of userspace
PRODUCT_PACKAGES += \
    fastbootd \
    update_engine_sideload

# The LED controller of this board is on I2C (see select() in vendor/example/opal/flags).
$(call soong_config_set,opal,bus,i2c)
