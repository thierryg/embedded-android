#!/system/bin/sh
# powercut.sh [BYTES] - what remains of a file after a power cut? Run it on the device, as root.
#
# For each method of "update" and each kind of cut, the script makes a small f2fs volume in a
# file, writes a configuration on it, changes it, cuts, mounts again, and prints the content.
# BYTES is the size of the configuration (default: 8000). Below about 3 KB, f2fs keeps the
# data in the inode. Nothing outside of the directory powercut.d is touched.
size=${1:-8000}
cd "$(dirname "$0")" || exit 1
D=powercut.d
mkdir $D || exit 1
dev=
clean() {
    umount -D $D/mnt 2>/dev/null
    [ -n "$dev" ] && losetup -d "$dev"
    rm -f $D/disk
    rmdir $D/mnt $D
}
trap clean EXIT
mkdir $D/mnt
truncate -s 128M $D/disk
# umount -D: without this option, umount also detaches the loop device.
dev=$(losetup -fs $D/disk) || exit 1

printf '%-12s %-11s %s\n' method cut 'after the restart'
for cut in nosync checkpoint; do
    for method in truncate rename rename-sync append append-sync; do
        make_f2fs -q -f "$dev" >/dev/null 2>&1 || exit 1
        mount -t f2fs "$dev" $D/mnt || exit 1
        echo speed=1 > $D/mnt/config
        sync
        ./update $method $D/mnt/config $cut $size
        umount -D $D/mnt
        mount -t f2fs "$dev" $D/mnt || exit 1
        case $method in
        append*) text="$(grep -c record $D/mnt/config) records of 100" ;;
        *) text=$(tr -d '\000#' < $D/mnt/config)
           text="${text:-NO CONTENT}, $(stat -c %s $D/mnt/config) bytes" ;;
        esac
        printf '%-12s %-11s %s\n' $method $cut "$text"
        umount -D $D/mnt
    done
done
