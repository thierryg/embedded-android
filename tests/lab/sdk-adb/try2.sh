#!/bin/bash
# try2.sh - commands of the card "images", on the images of the CI build
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
. $LAB/tmpI/env
mkdir -p $S/w/cvd/I-img; H="bash $C host bash -c"
W=$S/w/cvd/I-img
cat > $W/in.sh <<'I'
cd "$1"; V=$2
r() { echo "--- $*" | cut -c1-150; "$@" 2>&1 | head -${N:-4} | cut -c1-140; }
r file $V/super.img $V/boot.img $V/vendor_boot.img
r unpack_bootimg --boot_img $V/boot.img --out out
r unpack_bootimg --boot_img $V/vendor_boot.img --out outv --format=mkbootimg
unpack_bootimg --boot_img $V/vendor_boot.img --out outv --format=mkbootimg > args
sh -c "mkbootimg $(cat args) --vendor_boot new.img" && ls -l new.img | awk '{print $5}'
unpack_bootimg --boot_img new.img --out outn --format=mkbootimg | sed s/outn/outv/g | cmp - args && echo same-arguments
unpack_bootimg --boot_img $V/init_boot.img --out outi >/dev/null; mkdir -p rd; (cd rd; lz4 -dc ../outi/ramdisk | cpio -idm 2>&1 | tail -1; ls)
mkbootfs rd | lz4 -l -12 > rd.lz4; ls -l rd.lz4 | awk '{print $5}'
r mkbootimg --header_version 4 --ramdisk rd.lz4 -o init_boot.img
r mkbootimg --header_version 4 --kernel out/kernel --os_version 17.0.0 --os_patch_level 2026-12 -o boot.img
r avbtool info_image --image $V/boot.img
r avbtool add_hash_footer --image boot.img --partition_name boot --partition_size 67108864
openssl genrsa -out key.pem 4096 2>/dev/null
openssl genrsa -out key2.pem 4096 2>/dev/null; r avbtool extract_public_key --key key2.pem --output system.avbpubkey
r avbtool make_vbmeta_image --output vbmeta.img --algorithm SHA256_RSA4096 --key key.pem --rollback_index 1764547200 --include_descriptors_from_image boot.img --chain_partition vbmeta_system:1:system.avbpubkey
N=40 r avbtool verify_image --image vbmeta.img
echo; r avbtool info_image --image vbmeta.img
head -c 4000000 /dev/zero > sys.raw; mkdir -p t/etc; echo hi > t/etc/x; r mkfs.erofs -zlz4hc --mount-point /vendor sys.img t
truncate -s 4096000 sys.img
r dump.erofs --ls --path=/etc sys.img; r dump.erofs --cat --path=/etc/x sys.img; rm -rf t2; r fsck.erofs --extract=t2 sys.img; cat t2/etc/x
r lpmake -d 1073741824 -m 65536 -s 3 -g grp_a:1069547520 -p system_a:readonly:4096000:grp_a -i system_a=sys.img -S -o super.img
r simg2img super.img super.raw; ls -lsh super.raw | awk '{print $1,$6}'; r img2simg super.raw super2.img; r append2simg super2.img sys.img
A=$(ls $3/*.apex | head -1); r deapexer info $A; r deapexer list --size $A
I
$H "bash $W/in.sh $W $S/w/cvd $W" </dev/null
