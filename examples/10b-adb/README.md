# 10b-adb: scripts around adb

`adbkit.sh` collects the pieces that most scripts need: run a command on every device, pass
arguments without damage, wait for the end of the boot, take a screenshot, follow the log of one
application, copy a directory with its owners. It needs only bash and `adb`.

    ./adbkit.sh each shell getprop ro.build.version.sdk
    ./adbkit.sh run ls -l "/sdcard/Download/a file with spaces.pdf"
    ./adbkit.sh boot 120 && ./adbkit.sh shot home.png
    ./adbkit.sh log org.example.app -v color
    ./adbkit.sh save /system/etc/selinux policy.tar     # needs a userdebug build

`make check` first shows the traps (standard input, exit status, quotes, end of line), then each
function of the kit. Expected result: `21 passed`. With the adb of your machine and your own
device: `AA_ADB=adb make check`.

`cfadb.sh` is the `adb` of the virtual device in its container, with a standard input.
