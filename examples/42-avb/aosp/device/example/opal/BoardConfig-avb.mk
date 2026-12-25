# BoardConfig-avb.mk - Verified Boot of the product: included by BoardConfig.mk.
# The files are public keys or test keys: the release is signed again (sign_target_files_apks).

# [snippet:board]
BOARD_AVB_ENABLE := true
opal_avb := device/example/opal/keys/avb

# The key that the bootloader contains, and the rollback index: the date of the security patch.
BOARD_AVB_ALGORITHM := SHA256_RSA4096
BOARD_AVB_KEY_PATH := $(opal_avb)/product.pem
BOARD_AVB_ROLLBACK_INDEX := $(PLATFORM_SECURITY_PATCH_TIMESTAMP)

# The platform is chained: it can be updated without the vendor, with its own key.
BOARD_AVB_VBMETA_SYSTEM := system system_ext product
BOARD_AVB_VBMETA_SYSTEM_KEY_PATH := $(opal_avb)/system.pem
BOARD_AVB_VBMETA_SYSTEM_ALGORITHM := SHA256_RSA4096
BOARD_AVB_VBMETA_SYSTEM_ROLLBACK_INDEX := $(PLATFORM_SECURITY_PATCH_TIMESTAMP)
BOARD_AVB_VBMETA_SYSTEM_ROLLBACK_INDEX_LOCATION := 1

# The kernel comes from another team.
BOARD_AVB_BOOT_KEY_PATH := $(opal_avb)/boot.pem
BOARD_AVB_BOOT_ALGORITHM := SHA256_RSA4096
BOARD_AVB_BOOT_ROLLBACK_INDEX := $(PLATFORM_SECURITY_PATCH_TIMESTAMP)
BOARD_AVB_BOOT_ROLLBACK_INDEX_LOCATION := 2
# [/snippet]
