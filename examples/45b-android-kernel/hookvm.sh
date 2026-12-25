#!/bin/bash
# hookvm.sh - load the module that uses a vendor hook in the kernel of ack-kernel.sh, in QEMU.
#
# Usage: hookvm.sh MODULE.ko
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$here/../env.sh"
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
mkdir "$work"/{bin,proc,sys}
cp "$(command -v busybox)" "$work/bin/busybox"
cp "$1" "$work/hook.ko"
cat > "$work/init" <<'INIT'
#!/bin/busybox sh
# init - the only program of the virtual machine
/bin/busybox mount -t proc p /proc
/bin/busybox mount -t sysfs s /sys
b=/bin/busybox
echo; echo "Linux $($b uname -r)"
echo "before: $($b grep -c Opal /proc/meminfo) line"
$b insmod /hook.ko && $b grep Opal /proc/meminfo
$b rmmod meminfo_hook && echo "after: $($b grep -c Opal /proc/meminfo) line"
$b dmesg | $b grep -E "BUG|WARNING|Oops"
$b poweroff -f
INIT
chmod +x "$work/init"
(cd "$work" && find . | cpio -o -H newc --quiet | gzip -1) > "$work.gz"
timeout 60 qemu-system-x86_64 -enable-kvm -cpu host -m 512 -nographic -no-reboot -nic none \
    -kernel "$AA_WORK/ackkernel/arch/x86/boot/bzImage" -initrd "$work.gz" \
    -append "console=ttyS0 quiet panic=-1" < /dev/null | tr -d '\r' | sed -n '/^Linux /,$p'
rm -f "$work.gz"
