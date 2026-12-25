---
title: Cuttlefish and GSI
subtitle: the reference virtual device; a generic system on your device
version: Android 17, December 2026
number: 14
size: 8.2
---

## Get it

| Command | Meaning |
|---|---|
| `m` after `lunch aosp_cf_x86_64_only_phone-...` | from your tree |
| `cvd fetch --default_build=BRANCH/TARGET` | from the servers of AOSP |
| `TARGET-img-BUILD.zip`, `cvd-host_package.tar.gz` | the two files to take in `ci.android.com` |

```
mkdir cf && cd cf
tar xf ../cvd-host_package.tar.gz
unzip ../aosp_cf_x86_64_only_phone-img-*.zip
HOME=$PWD ./bin/launch_cvd --daemon
./bin/adb devices            # 127.0.0.1:6520
HOME=$PWD ./bin/stop_cvd
```

The host needs `/dev/kvm`, the Debian package `cuttlefish-base`, and a user in the groups `kvm`, `cvdnetwork`, `render`.

## cvd

| Command | Meaning |
|---|---|
| `cvd create`, `cvd start`, `cvd stop` | make and start; stop; the disks are kept |
| `cvd create @ab/BRANCH/TARGET` | download a build, then start it |
| `cvd fleet`, `cvd ps` | devices that run |
| `cvd status`, `cvd logs` | state; list of the logs |
| `cvd restart`, `cvd powerwash` | restart; back to the first start |
| `cvd remove`, `cvd reset` | one group; everything, by force |
| `cvd powerbtn`, `cvd suspend`, `resume` | button; suspend the machine |
| `cvd snapshot_take` | save the complete state |
| `cvd display add --display=...` | plug a screen in |
| `cvd bugreport` | logs of the device and of the host |
| `cvd load spec.json` | several devices from a description |
| `cvd -instance_name=NAME CMD` | choose the device |

## Options of launch_cvd

| Option | Meaning |
|---|---|
| `--daemon` | give the terminal back when the boot is complete |
| `--cpus=4 --memory_mb=4096` | size |
| `--num_instances=2`, `--base_instance_num=3` | several devices |
| `--display0=width=1280,height=800,dpi=160` | screen; `--display1=...` |
| `--start_webrtc=true` | screen in the browser, `https://localhost:8443` |
| `--gpu_mode=guest_swiftshader` | software rendering; `gfxstream`: GPU of the host |
| `--kernel_path=F --initramfs_path=F` | your kernel, your modules |
| `--extra_kernel_cmdline="..."` | parameters of the kernel |
| `--extra_bootconfig_args="androidboot.x=y"` | bootconfig |
| `--noresume` | forget what was written |
| `--system_image_dir=DIR` | other images; `--super_image=F`, `--boot_image=F` |
| `--console=true` | serial console: `screen launcher/console` |
| `--kgdb=true`, `--gdb_port=1234` | kernel debugger |
| `--pause_in_bootloader=true` | stop in U-Boot |
| `--data_policy=always_create` | new `userdata`; `--blank_data_image_mb=8192` |
| `--record_screen=true` | video of the screen |
| `--report_anonymous_usage_stats=n` | answer the question in a script |

## Files of an instance

| Path | Meaning |
|---|---|
| `cuttlefish/instances/cvd-1/logs/` | `kernel.log`, `logcat`, `launcher.log` |
| `cuttlefish/instances/cvd-1/tombstones/` | native crashes, sent to the host |
| `overlay.img` | what the device wrote on its disks |
| `cuttlefish_config.json` | all the choices |

Ports: adb 6520 for the first device, 6521 for the second. fastboot uses the same address: `fastboot -s tcp:127.0.0.1:6520`.

## In this book: cvd.sh

| Command | Meaning |
|---|---|
| `examples/cuttlefish/cvd.sh fetch`, `start`, `stop` | everything in a container |
| `cvd.sh adb ARGS`, `cvd.sh sh CMD` | adb; a command as root |
| `cvd.sh host TOOL ARGS` | `avbtool`, `lpmake`, `mkbootimg`... |
| `cvd.sh log kernel` | also `logcat`, `launcher` |
| `CVD_NUM=2 cvd.sh start` | a second device, to break |
| `CVD_CPUS`, `CVD_MEM`, `AA_WORK` | size; directory |

## GSI: a generic system

| Image | Meaning |
|---|---|
| `gsi_arm64-...`, `aosp_arm64-...` | from `ci.android.com`, or `lunch aosp_arm64-...; m` |
| `gsi_gms_arm64-...` | with Google services: Android developer site, with a license |

If the GSI has the same fault as your system, look for it in `vendor` or the kernel.

```
adb reboot bootloader           # unlocked device
fastboot --disable-verity --disable-verification \
         flash vbmeta vbmeta.img
fastboot reboot fastboot        # fastbootd
fastboot delete-logical-partition product_a   # if no space
fastboot flash system system.img
fastboot -w reboot
```

## DSU: try it without writing

| Command | Meaning |
|---|---|
| Developer options, DSU Loader | on a certified device |
| `gsi_tool status` | `normal`, `installed`, `running` |
| `gsi_tool enable -s`, `disable` | start it once; go back |
| `gsi_tool wipe` | remove it |

```
adb push system.raw.gz /storage/emulated/0/Download/
adb shell am start-activity \
 -n com.android.dynsystem/.VerificationActivity \
 -a android.os.image.action.START_INSTALL \
 -d file:///storage/emulated/0/Download/system.raw.gz \
 --el KEY_SYSTEM_SIZE $(du -b system.raw | cut -f1) \
 --el KEY_USERDATA_SIZE 8589934592
```

> The image must be signed with a key that the device knows (`avb_keys` in its `fstab`): Google's GSI, or your own.

## Which virtual device?

| Need | Meaning |
|---|---|
| platform, HAL, boot, OTA, kernel, CI | Cuttlefish |
| applications, Play Store, macOS, Windows | emulator of the SDK |
| your vendor partition | your device with a GSI |
