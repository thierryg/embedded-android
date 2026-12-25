#!/bin/bash
# repack.sh - add files to the generic ramdisk, and sign the new init_boot.img with our own key
#
# Usage: repack.sh DIRECTORY NEW_IMAGE      the files of DIRECTORY are added to the ramdisk
# An unlocked device accepts the result:    fastboot flash init_boot NEW_IMAGE
set -euo pipefail
files=$(realpath "$1") out=$(realpath "$2")
cd "$(dirname "$0")"
. ../env.sh
images=$AA_WORK/cvd
name=repack-$$                                 # a directory that the tools of the container see
tmp=$images/$name
mkdir "$tmp"
trap 'rm -rf "$images/repack-$$"' EXIT
host() { ../cuttlefish/cvd.sh host "$@"; }

# [snippet:repack]
# 1. Take the image apart. The tool prints the arguments that build it again.
args=$(host unpack_bootimg --boot_img init_boot.img --out "$name" --format=mkbootimg)

# 2. The new files go into an archive of their own. The kernel accepts several archives in a
#    row, and unpacks them in order: the last version of a file wins. Correct the modes: init
#    refuses a file of properties or a .rc file that the group can write ("insecure file").
cp -r "$files" "$tmp/files" && chmod -R go-w "$tmp/files"
(cd "$tmp/files" && find . -type f | cpio -o -H newc -R 0:0 --quiet) > "$tmp/extra.cpio"
host lz4 -l -q -12 "$name/extra.cpio" "$name/extra.lz4"
cat "$tmp/extra.lz4" >> "$tmp/ramdisk"

# 3. Put the image together, then add the footer that Verified Boot reads.
eval "host mkbootimg $args --output $name/new.img"
openssl genrsa -out "$tmp/key.pem" 2048 2> /dev/null
host avbtool add_hash_footer --image "$name/new.img" --partition_name init_boot \
    --partition_size $((8 << 20)) --algorithm SHA256_RSA2048 --key "$name/key.pem"
# [/snippet]
cp "$tmp/new.img" "$out"
