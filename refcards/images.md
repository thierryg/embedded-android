---
title: Images and signing
subtitle: avbtool, mkbootimg, lpdump, simg2img, apksigner, aapt2, zipalign, deapexer
version: Android 17, December 2026
number: 7
size: 8.2
---

## What is in an image

| Image | Meaning |
|---|---|
| `boot.img` | kernel (GKI); boot image version 4 |
| `init_boot.img` | generic ramdisk: first stage of init |
| `vendor_boot.img` | vendor ramdisks, DTB, command line, bootconfig |
| `dtbo.img` | device tree overlays: `mkdtboimg dump FILE` |
| `super.img` | logical partitions `system`, `vendor`, `product`... |
| `system.img`, `vendor.img`... | EROFS or ext4, hash tree and AVB footer at the end |
| `vbmeta*.img` | signatures and digests of the others |
| `userdata.img` | empty `/data`, f2fs or ext4 |

`file IMAGE` recognizes most formats. A sparse image begins with `3a ff 26 ed`.

## Sparse images

| Command | Meaning |
|---|---|
| `simg2img IN... OUT` | sparse to raw; accepts pieces of one image |
| `img2simg IN OUT` | raw to sparse |
| `append2simg SPARSE FILE` | add a raw file at the end |

## Boot images

```
unpack_bootimg --boot_img boot.img --out out
# the arguments that build it again:
unpack_bootimg --boot_img vendor_boot.img --out out \
    --format=mkbootimg > args
sh -c "mkbootimg $(cat args) --vendor_boot new.img"

mkbootimg --header_version 4 --kernel Image \
    --os_version 17.0.0 --os_patch_level 2026-12 -o boot.img
mkbootimg --header_version 4 --ramdisk rd.lz4 -o init_boot.img
```

| Command | Meaning |
|---|---|
| `--dtb`, `--vendor_ramdisk`, `--vendor_cmdline` | with `--vendor_boot OUT` |
| `--vendor_bootconfig FILE` | becomes `/proc/bootconfig` |
| `--ramdisk_type dlkm --ramdisk_name dlkm` | then `--vendor_ramdisk_fragment FILE` |
| `lz4 -dc ramdisk \| cpio -idm` | open a ramdisk |
| `mkbootfs DIR \| lz4 -l -12` | make one: `lz4` must be in the legacy format |

## super

| Command | Meaning |
|---|---|
| `lpdump super.img` | on the device: `lpdump`; `--slot=1`, `-j` JSON, `-a` all |
| `lpunpack [-p system_a] super.img DIR` | extract; from a raw image |
| `lpmake`, `lpadd SUPER PART GROUP [IMAGE]` | build; add or `--replace` one partition |

```
lpmake -d 8589934592 -m 65536 -s 3 -g grp_a:8585740288 \
    -p system_a:readonly:1073741824:grp_a \
    -i system_a=system.img -S -o super.img
```

## File systems

| Command | Meaning |
|---|---|
| `dump.erofs --ls --path=/etc F` | list; `--cat --path=/build.prop` prints a file |
| `fsck.erofs --extract=DIR F` | extract everything |
| `mkfs.erofs -zlz4hc --mount-point /vendor O DIR` | with `--file-contexts=F`, `--fs-config-file=F` |
| `debugfs -R 'ls -l /' F` | ext4; `rdump / DIR` extracts |
| `mke2fs`, `e2fsdroid` | ext4 with SELinux labels and owners |
| `mount -o ro,loop F DIR` | both types; raw images only |

## avbtool

| Command | Meaning |
|---|---|
| `avbtool info_image --image F` | descriptors, algorithm, rollback index, flags |
| `avbtool verify_image --image vbmeta.img` | checks the images in the same directory |
| `--follow_chain_partitions` | necessary with `verify_image` when images are chained |
| `avbtool extract_public_key --key K --output P` | for the bootloader, or `fastboot flash avb_custom_key` |
| `avbtool add_hash_footer` | small images: `boot`, `init_boot`, `dtbo` |
| `avbtool add_hashtree_footer` | file systems: dm-verity |
| `avbtool erase_footer`, `resign_image` | remove the footer; new key |
| `avbtool make_vbmeta_image` | the image that signs the others |

```
avbtool add_hash_footer --image boot.img \
    --partition_name boot --partition_size 67108864
avbtool make_vbmeta_image --output vbmeta.img \
    --algorithm SHA256_RSA4096 --key key.pem \
    --rollback_index 1796083200 \
    --include_descriptors_from_image boot.img \
    --chain_partition vbmeta_system:1:system.avbpubkey
```

Flags of `vbmeta`: 1 no hash tree (`--disable-verity`), 2 no verification. On the device: `avbctl get-verity` (root).

## APK

| Command | Meaning |
|---|---|
| `aapt2 dump badging F.apk` | name, versions, SDK, features; also `permissions`, `strings`, `resources` |
| `aapt2 dump xmltree --file AndroidManifest.xml F` | binary XML to text |
| `aapt2 compile --dir res -o r.zip` | then `aapt2 link -I android.jar --manifest M -o F r.zip` |
| `aapt2 diff A.apk B.apk` | resources that changed |
| `zipalign -P 16 -f 4 IN OUT` | libraries aligned on 16 KB pages; before the signature |
| `zipalign -c -P 16 -v 4 F` | check |
| `apksigner sign --ks K.p12 F.apk` | `--ks-pass file:P`; or `--key K.pk8 --cert C.x509.pem` |
| `apksigner verify --print-certs -v F` | schemes and certificates |
| `apksigner rotate`, `lineage` | change of key, scheme v3 |
| `dexdump -d classes.dex` | code; `dexdump -f` header |
| `bundletool build-apks --bundle=F.aab --output=O` | then `install-apks --apks=O` |

## APEX

| Command | Meaning |
|---|---|
| `deapexer list F.apex` | `--size`, `-Z`; without a tree: `--debugfs_path`, `--fsckerofs_path` |
| `deapexer info F.apex` | manifest: name, version |
| `deapexer extract F.apex DIR` | content |
| `deapexer decompress --input F.capex --output O` | compressed APEX |
| `apexer --manifest M --file_contexts C --key K DIR F` | build; then `apksigner` for the outside |
| `adb install F.apex`, `cmd -w apexservice getActivePackages` | staged until the reboot (root) |

## Release: keys and OTA

| Command | Meaning |
|---|---|
| `development/tools/make_key NAME SUBJECT` | `releasekey platform shared media networkstack`... |
| `sign_target_files_apks -o -d KEYS IN OUT` | replaces the test keys; `--avb_vbmeta_key`... |
| `--extra_apks a.apk,b.apex=KEY` | also `--extra_apex_payload_key` |
| `img_from_target_files IN OUT.zip` | images for `fastboot update` |
| `ota_from_target_files -k KEY IN OUT.zip` | complete update; `-i OLD` incremental, `--partial "boot"` |
| `delta_generator`, `payload.bin` | content of the update, applied by `update_engine` |
| `update_engine_client --update --payload=URL ...` | `--follow`, `--cancel`, `--reset_status`, `--merge` (root) |
| `bootctl get-current-slot` | `hal-info`, `mark-boot-successful` (root) |

> The test keys of `build/make/target/product/security` are public: a device signed with them accepts applications and updates of anybody.
