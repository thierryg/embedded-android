# 09-images: decode the images of Android

| File | Content |
|---|---|
| `aimg.py` | decodes boot, vendor_boot, super, sparse, and vbmeta images; Python, standard library only |
| `aimg.sh` | the same commands and the same output with `od`, `dd`, and `openssl` |
| `repack.sh` | adds files to the generic ramdisk and signs the new `init_boot.img` |
| `try-ramdisk.sh` | starts the kernel of the device with a generic ramdisk in QEMU, and runs a command there |
| `test.sh` | compares both versions with `unpack_bootimg`, `lpdump`, `simg2img`, and `avbtool` |
| `test-boot.sh` | starts a second virtual device with a repacked ramdisk (2 minutes, not in `make check`) |

    ./aimg.py info FILE [SLOT]
    ./aimg.py extract super.img vendor_a vendor.img
    ./aimg.py unsparse system.simg system.img
    ./aimg.py verify vbmeta.img          # with the other images in the same directory
    ./repack.sh DIRECTORY NEW_IMAGE      # the files of DIRECTORY are added to the ramdisk
    ./try-ramdisk.sh NEW_IMAGE "ls /"    # needs /dev/kvm and qemu-system-x86_64
    make check

The images are those of the virtual device (`../cuttlefish/cvd.sh fetch`), in `$AA_WORK/cvd`. They are only read:
the running device uses the same files. The test takes 20 seconds; the part with `lpdump` needs the
running device.

Limits: boot headers of version 3 and 4 only; RSA signatures only; for a hash tree, only the root is
checked.

Tested with the images of Android 17 QPR2 (build CP4A.261205.010): 22 checks passed.
