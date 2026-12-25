# fstab.opal - file systems of the board opal (the same file for init, recovery and vold).
# source                      mount point type  options                        flags of fs_mgr
system                        /system     erofs ro                             wait,slotselect,logical,first_stage_mount,avb=vbmeta_system,avb_keys=/avb
system_ext                    /system_ext erofs ro                             wait,slotselect,logical,first_stage_mount,avb=vbmeta_system
product                       /product    erofs ro                             wait,slotselect,logical,first_stage_mount,avb=vbmeta_system
system_dlkm                   /system_dlkm erofs ro                            wait,slotselect,logical,first_stage_mount,avb
vendor                        /vendor     erofs ro                             wait,slotselect,logical,first_stage_mount,avb
vendor_dlkm                   /vendor_dlkm erofs ro                            wait,slotselect,logical,first_stage_mount,avb
odm                           /odm        erofs ro                             wait,slotselect,logical,first_stage_mount,avb
/dev/block/by-name/metadata   /metadata   ext4  nodev,noatime,nosuid           wait,check,formattable,first_stage_mount
/dev/block/by-name/userdata   /data       f2fs  nodev,noatime,nosuid,inlinecrypt latemount,wait,check,quota,formattable,fileencryption=aes-256-xts,keydirectory=/metadata/vold/metadata_encryption,checkpoint=fs
/dev/block/by-name/misc       /misc       emmc  defaults                       defaults
/dev/block/by-name/boot       /boot       emmc  defaults                       recoveryonly,slotselect
/dev/block/by-name/vendor_boot /vendor_boot emmc defaults                      recoveryonly,slotselect
