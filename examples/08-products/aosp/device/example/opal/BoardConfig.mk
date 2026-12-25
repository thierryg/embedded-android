# device/example/opal/BoardConfig.mk - the hardware: processor, partitions, kernel, signatures
# Read after the product makefiles, only for the device named by PRODUCT_DEVICE.
include build/make/target/board/BoardConfigMainlineCommon.mk

# [snippet:arch]
TARGET_BOARD_PLATFORM := opal
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-2a
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_VARIANT := cortex-a55
# [/snippet]

# [snippet:kernel]
# The generic kernel (GKI), prebuilt. boot.img contains nothing else.
KERNEL_DIR := kernel/prebuilts/6.18/arm64
PRODUCT_COPY_FILES += $(KERNEL_DIR)/kernel-6.18:kernel
BOARD_USES_GENERIC_KERNEL_IMAGE := true
BOARD_BOOT_HEADER_VERSION := 4
BOARD_INIT_BOOT_HEADER_VERSION := 4
BOARD_MKBOOTIMG_ARGS += --header_version $(BOARD_BOOT_HEADER_VERSION)
BOARD_MKBOOTIMG_INIT_ARGS += --header_version $(BOARD_INIT_BOOT_HEADER_VERSION)
BOARD_RAMDISK_USE_LZ4 := true

# What depends on the board is in vendor_boot: device tree, modules, command line
BOARD_INCLUDE_DTB_IN_BOOTIMG := true
BOARD_PREBUILT_DTBIMAGE_DIR := device/example/opal-kernel/dtb
BOARD_MOVE_RECOVERY_RESOURCES_TO_VENDOR_BOOT := true
BOARD_VENDOR_RAMDISK_KERNEL_MODULES := $(wildcard device/example/opal-kernel/first_stage/*.ko)
BOARD_VENDOR_KERNEL_MODULES := $(wildcard device/example/opal-kernel/modules/*.ko)
BOARD_SYSTEM_KERNEL_MODULES := $(wildcard $(KERNEL_DIR)/*.ko)
BOARD_KERNEL_CMDLINE += console=ttyS0,115200 printk.devkmsg=on
BOARD_BOOTCONFIG += androidboot.hardware=opal androidboot.boot_devices=soc/11230000.mmc
# [/snippet]

# [snippet:partitions]
# Partitions with a fixed size, as declared in the partition table of the board
BOARD_BOOTIMAGE_PARTITION_SIZE := 67108864
BOARD_INIT_BOOT_IMAGE_PARTITION_SIZE := 8388608
BOARD_VENDOR_BOOTIMAGE_PARTITION_SIZE := 67108864
BOARD_USERDATAIMAGE_PARTITION_SIZE := 8589934592
BOARD_USERDATAIMAGE_FILE_SYSTEM_TYPE := f2fs
TARGET_USERIMAGES_USE_F2FS := true
BOARD_FLASH_BLOCK_SIZE := 512

# super: one region, in which the read-only partitions are resized by each update
BOARD_SUPER_PARTITION_SIZE := 5368709120 # 5 GiB
BOARD_SUPER_PARTITION_GROUPS := opal_dynamic
BOARD_OPAL_DYNAMIC_PARTITION_LIST := system system_ext product vendor vendor_dlkm system_dlkm odm
BOARD_OPAL_DYNAMIC_SIZE := 5364514816 # 5 GiB - 4 MiB of metadata
# [/snippet]

# [snippet:images]
# One image for each partition, all in EROFS
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_SYSTEM_EXTIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_PRODUCTIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_USES_VENDORIMAGE := true
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_USES_ODMIMAGE := true
BOARD_ODMIMAGE_FILE_SYSTEM_TYPE := erofs
TARGET_COPY_OUT_ODM := odm
BOARD_USES_VENDOR_DLKMIMAGE := true
BOARD_VENDOR_DLKMIMAGE_FILE_SYSTEM_TYPE := erofs
TARGET_COPY_OUT_VENDOR_DLKM := vendor_dlkm
BOARD_USES_SYSTEM_DLKMIMAGE := true
BOARD_SYSTEM_DLKMIMAGE_FILE_SYSTEM_TYPE := erofs
TARGET_COPY_OUT_SYSTEM_DLKM := system_dlkm
# [/snippet]

# [snippet:avb]
# Verified boot. These keys are public test keys: a product needs its own, kept in an HSM.
BOARD_AVB_ENABLE := true
BOARD_AVB_ALGORITHM := SHA256_RSA4096
BOARD_AVB_KEY_PATH := external/avb/test/data/testkey_rsa4096.pem
# /system, /system_ext, and /product have their own signature, to be updated alone (GSI)
BOARD_AVB_VBMETA_SYSTEM := system system_ext product
BOARD_AVB_VBMETA_SYSTEM_KEY_PATH := external/avb/test/data/testkey_rsa2048.pem
BOARD_AVB_VBMETA_SYSTEM_ALGORITHM := SHA256_RSA2048
BOARD_AVB_VBMETA_SYSTEM_ROLLBACK_INDEX := $(PLATFORM_SECURITY_PATCH_TIMESTAMP)
BOARD_AVB_VBMETA_SYSTEM_ROLLBACK_INDEX_LOCATION := 1
# [/snippet]

# [snippet:ota]
# A/B updates: two slots, and the partitions that an update may contain
AB_OTA_UPDATER := true
AB_OTA_PARTITIONS += \
    boot init_boot vendor_boot vbmeta vbmeta_system \
    system system_ext product vendor vendor_dlkm system_dlkm odm
TARGET_RECOVERY_FSTAB := device/example/opal/config/fstab.opal
TARGET_RECOVERY_PIXEL_FORMAT := RGBX_8888
# [/snippet]

# SELinux policy of the vendor side
BOARD_VENDOR_SEPOLICY_DIRS += device/example/opal/sepolicy/vendor

# The board name and the minimum versions of the firmware that fastboot verifies
TARGET_BOOTLOADER_BOARD_NAME := opal
TARGET_BOARD_INFO_FILE := device/example/opal/board-info.txt
