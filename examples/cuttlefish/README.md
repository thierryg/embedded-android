# The virtual device

`cvd.sh` downloads and runs [Cuttlefish](https://source.android.com/docs/devices/cuttlefish), the reference
virtual device of AOSP: the same images as a phone (bootloader, `boot`, `super`, `userdata`), on virtual hardware. All the other examples use it.

    ./cvd.sh fetch              # 2.2 GB to download, 4 GB on the disk
    ./cvd.sh start              # one to three minutes
    ./cvd.sh adb shell          # adb of the device
    ./cvd.sh sh id              # a command as root
    ./cvd.sh host avbtool ...   # a tool of the host package
    ./cvd.sh log kernel         # logs: kernel, logcat, launcher
    ./cvd.sh stop

Requirements: Linux on x86_64, Docker, `/dev/kvm` accessible to your user, 8 GB of free memory, 15 GB of disk (each start wants 8.6 GB free where Docker keeps its containers). No program is installed on your machine, and
none runs there as root: everything is inside a container, which receives KVM, the vsock and TUN devices, and the right to configure its own network.

Everything goes into `~/android-lab`; set `AA_WORK` to choose another directory. The version is fixed in `../env.sh`, so that the outputs printed in the book remain
comparable. Set `CF_BUILD` to the number of another build of `aosp-android-latest-release` on <https://ci.android.com> to change it.

`cvd.sh adb` does not forward its standard input: copy a script to the device instead of `adb shell sh < script`.

## The fastboot modes

The device has both of them, that of the bootloader (U-Boot) and `fastbootd`. They answer on the address of adb:

    ./cvd.sh adb reboot bootloader        # wait about ten seconds
    ./cvd.sh fastboot getvar product
    ./cvd.sh fastboot reboot fastboot     # fastbootd, for the logical partitions
    ./cvd.sh fastboot getvar is-userspace
    ./cvd.sh fastboot reboot

The first command that follows a restart may wait for ever: put `timeout 5` before it, and try again. Use the second device,
because an unlocking or a wrong image makes you start again from the original disks (`./cvd.sh start --resume=false`).

## Several devices

`CVD_NUM=2 ./cvd.sh start` starts a second, independent device (address 127.0.0.1:6521). The tests that restart or modify the system use it.

To use a physical device instead: `AA_ADB=adb make check`. The tests that need root require a `userdebug` build.

`make -C .. check` prints SKIP for the examples that need a device if none is running.
