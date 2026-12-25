#!/bin/bash
# bench-copy.sh - version of 47-filesystems/bench.sh that made the table of the book.
# Used by: ch. 47, table of the ten images.
# bench.sh - measure the images of images.sh in a virtual machine with a small Linux 7.3.
#
# Usage: bench.sh IMAGES [MB_PER_S IOPS]
#
# The images are virtual disks. With two more arguments QEMU limits their throughput and the number
# of requests per second, to resemble a real storage chip. The images for raw flash are written to a
# NAND simulated in memory. The processor is the one of this machine: compare the lines with
# each other, not with a phone. Put IMAGES in a tmpfs, or the disk of the host is measured.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$here/../env.sh"
images=$(realpath "$1") mb=${2:-0} iops=${3:-0}
kernel=$AA_WORK/fskernel
work=$(mktemp -d "$images/vm.XXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work"/{bin,proc,sys,dev,mnt}
cp "$(command -v busybox)" "$work/bin/busybox"
cp "$here/bin/fsbench" "$work/"
find "$kernel" -name nandsim.ko -exec cp {} "$work/" \;

disks=() names=()
disk() { # NAME: a disk of the machine; it is /dev/vda, /dev/vdb... in the order of the calls
    [ -f "$images/$1.img" ] || return 0
    disks+=(-drive "file=$images/$1.img,format=raw,if=none,id=d${#names[@]},cache=unsafe$2"
            -device "virtio-blk-pci,drive=d${#names[@]}")
    names+=("$1")
}
limit=
[ "$mb" = 0 ] || limit=,throttling.bps-read=$((mb * 1000000)),throttling.iops-read=$iops
for name in ext4 erofs-plain erofs-lz4 erofs-lz4hc erofs-64k squash-lz4 squash-zstd squash-xz; do
    disk "$name" ",readonly=on$limit"
done
if [ "$mb" = 0 ]; then      # the flash images are tested once, they do not depend on the disk
    if [ -f "$images/ubifs-zstd.img" ]; then
        printf '[fs]\nmode=ubi\nimage=%s\nvol_id=0\nvol_type=dynamic\nvol_name=fs\nvol_flags=autoresize\n' \
            "$images/ubifs-zstd.img" > "$work/ubi.ini"
        /usr/sbin/ubinize -o "$images/ubi.img" -m 2048 -s 512 -p 128KiB "$work/ubi.ini" >/dev/null 2>&1
    fi
    disk ubi ,readonly=on
    disk jffs2-zlib ,readonly=on
    truncate -s 256M "$images/blank-ext4.img" "$images/blank-f2fs.img"
    /sbin/mke2fs -q -F -t ext4 "$images/blank-ext4.img"
    /usr/sbin/mkfs.f2fs -f -q "$images/blank-f2fs.img" >/dev/null
    disk blank-ext4 ""
    disk blank-f2fs ""
fi
echo "${names[*]}" > "$work/names"

cat > "$work/init" <<'INIT'
#!/bin/busybox sh
# init - the only script of the virtual machine: one line of result for each disk
/bin/busybox --install -s /bin
export PATH=/bin
mount -t proc p /proc; mount -t sysfs s /sys; mount -t devtmpfs d /dev
measure() { # NAME TYPE DEVICE: mount, read everything, read at random places
    m=$(/fsbench mount $2 $3) && r=$(/fsbench read /mnt) && s=$(/fsbench random /mnt 3000)
    echo "$1 | $m | $r | $s"
    umount /mnt
}
set -- $(cat /names)
for disk in a b c d e f g h i j k l; do
    [ $# -gt 0 ] || break
    name=$1 dev=/dev/vd$disk; shift
    case $name in
    ext4)        measure $name ext4 $dev ;;
    erofs-*)     measure $name erofs $dev ;;
    squash-*)    measure $name squashfs $dev ;;
    ubi|jffs2-zlib)
        # a NAND chip of 512 MB with two partitions of 2048 blocks
        [ -e /dev/mtd0 ] || insmod /nandsim.ko id_bytes=0x20,0xac,0x00,0x15 parts=2048
        if [ $name = ubi ]; then
            dd if=$dev of=/dev/mtd0 bs=128k 2>/dev/null
            /fsbench attach 0
            measure ubifs-zstd ubifs ubi0:fs
        else
            dd if=$dev of=/dev/mtd1 bs=128k 2>/dev/null
            measure $name jffs2 /dev/mtdblock1
        fi ;;
    blank-*)
        mount -t ${name#blank-} $dev /mnt
        echo "${name#blank-} | $(/fsbench sync /mnt/log 1000 vd$disk)"
        umount /mnt ;;
    esac
done 2>&1
poweroff -f
INIT
chmod +x "$work/init"
(cd "$work" && find . | cpio -o -H newc --quiet | gzip -1) > "$images/initrd.gz"
timeout 300 qemu-system-x86_64 -enable-kvm -cpu host -m 2048 -smp 4 -nographic -no-reboot -nic none \
    -kernel "$kernel/arch/x86/boot/bzImage" -initrd "$images/initrd.gz" "${disks[@]}" \
    -append "console=ttyS0 quiet panic=-1" </dev/null |
    tr -d '\r' | sed 's/.*\x1b\[2J//; /SeaBIOS/d; /iPXE/d; /Booting from ROM/d; /^ *$/d; /reboot: Power down/d'
