# BoardConfig-ota.mk - the part of BoardConfig.mk that updates need, for the board opal.

# [snippet:board]
# A/B: true is the default value since the variable is not required any more; say it anyway.
AB_OTA_UPDATER := true

# The images that a package contains. A partition that is not in this list is never updated.
AB_OTA_PARTITIONS += boot init_boot vendor_boot dtbo
AB_OTA_PARTITIONS += vbmeta vbmeta_system
AB_OTA_PARTITIONS += system system_ext product system_dlkm vendor vendor_dlkm odm

# One physical partition, "super", contains all the logical ones. With Virtual A/B it has the
# size of ONE set of images, plus room to grow for the life of the product.
BOARD_SUPER_PARTITION_SIZE := 4294967296
BOARD_SUPER_PARTITION_GROUPS := opal_dynamic_partitions
BOARD_OPAL_DYNAMIC_PARTITIONS_PARTITION_LIST := \
    system system_ext product system_dlkm vendor vendor_dlkm odm
# Size of super, less 4 MB for its metadata.
BOARD_OPAL_DYNAMIC_PARTITIONS_SIZE := 4290772992

# No partition "recovery": it is a ramdisk of vendor_boot, and has two slots like the rest.
BOARD_MOVE_RECOVERY_RESOURCES_TO_VENDOR_BOOT := true
TARGET_RECOVERY_FSTAB := device/example/opal/fstab.opal

# Verified boot. The rollback index only grows: the date of the security patch is a good value.
BOARD_AVB_ENABLE := true
BOARD_AVB_ALGORITHM := SHA256_RSA4096
BOARD_AVB_KEY_PATH := vendor/example/keys/opal_avb.pem
BOARD_AVB_ROLLBACK_INDEX := $(PLATFORM_SECURITY_PATCH_TIMESTAMP)
# [/snippet]

# Policy of the updater application, in the partition system_ext.
SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += device/example/opal/sepolicy
