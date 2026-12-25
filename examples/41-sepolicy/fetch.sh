#!/bin/bash
# fetch.sh - copy the SELinux policy of the running device: the CIL files that init would compile.
#
# Usage: fetch.sh        the files go to $AA_WORK/sepolicy/, with the compiled policy of the build
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../lib.sh"
need_device
out=$AA_WORK/sepolicy
mkdir -p "$out"
version=$(sh_root 'cat /vendor/etc/selinux/plat_sepolicy_vers.txt')
genfs=$(sh_root 'cat /vendor/etc/selinux/genfs_labels_version.txt')
# [snippet:files]
# The order of the command line that init builds in system/core/init/selinux.cpp.
files="/system/etc/selinux/plat_sepolicy.cil
/system/etc/selinux/plat_sepolicy_genfs_$genfs.cil
/system/etc/selinux/mapping/$version.cil
/system_ext/etc/selinux/system_ext_sepolicy.cil
/product/etc/selinux/product_sepolicy.cil
/vendor/etc/selinux/plat_pub_versioned.cil
/vendor/etc/selinux/vendor_sepolicy.cil"
# [/snippet]
: > "$out/order.part"
for file in $files /odm/etc/selinux/precompiled_sepolicy; do
    name=$(basename "$file")
    sh_root "gzip -c $file | base64" | base64 -d | gzip -d > "$out/$name.part"
    mv "$out/$name.part" "$out/$name"
    case $name in *.cil) echo "$name" >> "$out/order.part" ;; esac
done
mv "$out/order.part" "$out/order"
stat -c '%s %n' "$out"/*.cil "$out/precompiled_sepolicy"
