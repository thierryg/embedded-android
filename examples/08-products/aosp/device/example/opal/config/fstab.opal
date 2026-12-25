# device/example/opal/config/fstab.opal - what init mounts, and how
# <source> <mount point> <type> <mount options> <flags of fs_mgr>

# Read-only partitions in super: mounted by the first stage of init, verified by dm-verity
system     /system     erofs ro wait,logical,first_stage_mount,slotselect,avb=vbmeta_system,avb_keys=/avb
system_ext /system_ext erofs ro wait,logical,first_stage_mount,slotselect,avb=vbmeta_system
product    /product    erofs ro wait,logical,first_stage_mount,slotselect,avb=vbmeta_system
vendor     /vendor     erofs ro wait,logical,first_stage_mount,slotselect,avb=vbmeta
odm        /odm        erofs ro wait,logical,first_stage_mount,slotselect,avb=vbmeta
vendor_dlkm /vendor_dlkm erofs ro wait,logical,first_stage_mount,slotselect,avb=vbmeta
system_dlkm /system_dlkm erofs ro wait,logical,first_stage_mount,slotselect,avb=vbmeta

# Partitions of their own. /metadata must be readable before /data, whose keys it protects.
/dev/block/by-name/metadata /metadata ext4 noatime,nosuid,nodev wait,check,formattable,first_stage_mount
/dev/block/by-name/userdata /data f2fs noatime,nosuid,nodev,inlinecrypt latemount,wait,check,quota,formattable,fileencryption=aes-256-xts:aes-256-hctr2:inlinecrypt_optimized,keydirectory=/metadata/vold/metadata_encryption,checkpoint=fs

# Not mounted: known by recovery and by the updater
/dev/block/by-name/boot        /boot        emmc defaults recoveryonly,slotselect
/dev/block/by-name/init_boot   /init_boot   emmc defaults recoveryonly,slotselect
/dev/block/by-name/vendor_boot /vendor_boot emmc defaults recoveryonly,slotselect
/dev/block/by-name/misc        /misc        emmc defaults defaults

# Swap in compressed memory, and an SD card managed by vold
/dev/block/zram0 none swap defaults zramsize=50%
/devices/platform/soc/11240000.mmc* auto auto defaults voldmanaged=sdcard1:auto,encryptable=userdata
