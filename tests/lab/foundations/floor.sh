#!/bin/bash
# floor.sh - boot the generic kernel of Android with a user space of one program, and measure.
#
# Usage: floor.sh [RUNS]      default 5; environment: KERNEL, MEM (MB, 3072), CPUS (3)
# It prints one line for each run: seconds from the start of the kernel to the first program, memory
# used (MemTotal - MemAvailable), and number of processes, threads of the kernel included.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
kernel=${KERNEL:-$AA_WORK/gki/bzImage} mem=${MEM:-3072} cpus=${CPUS:-3}
work=$(mktemp -d "${TMPDIR:-/tmp}/floor.XXXXXX")
trap 'rm -rf "$work"' EXIT

# The root file system is a cpio archive in memory: one program and one script.
mkdir -p "$work/root/bin"
cp "$(command -v busybox)" "$work/root/bin/busybox"
ln -s busybox "$work/root/bin/sh"
install -m 755 "$here/init" "$work/root/init"
(cd "$work/root" && find . | cpio -o -H newc --quiet) | gzip -1 > "$work/initramfs.gz"
echo "user space: $(stat -c %s "$work/initramfs.gz") bytes compressed"

for ((i = 0; i < ${1:-5}; i++)); do
    timeout 60 qemu-system-x86_64 -enable-kvm -cpu host -m "$mem" -smp "$cpus" -nographic -no-reboot \
        -nic none -kernel "$kernel" -initrd "$work/initramfs.gz" \
        -append "console=ttyS0 8250.nr_uarts=1 quiet panic=-1" < /dev/null | tr -d '\r' | grep '^X' | tr -s ' ' | tr '\n' ';'; echo; continue; cat |
        awk '/^FLOOR uptime/ { t = $3 } /^FLOOR MemTotal/ { m = $3 } /^FLOOR MemAvailable/ { m -= $3 }
             /^FLOOR processes/ { printf "first program after %.2f s, %d MB used, %d processes\n",
                                         t, m / 1000, $3 }'
done
