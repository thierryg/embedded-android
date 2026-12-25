#!/bin/bash
# key-files.sh - the storage keys of a device: where each one is, and what protects it.
#
# Usage: key-files.sh        read only; prints the names and sizes of the files, never their content
set -uo pipefail
. "$(cd "$(dirname "$0")" && pwd)/../lib.sh"
need_device
# [snippet:files]
sh_root 'for dir in /metadata/vold/metadata_encryption/key /data/unencrypted/key \
        /data/misc/vold/user_keys/de/* /data/misc/vold/user_keys/ce/*/current; do
    how="synthetic password of the user"
    [ ! -f $dir/keymaster_key_blob ] || how="KeyMint, and $(stat -c %s $dir/secdiscardable) random bytes"
    echo "$dir: $(stat -c %s $dir/encrypted_key) bytes, encrypted by $how"
done'
# [/snippet]
echo "== userdata, in the device mapper (the key is hidden)"
sh_root 'dmctl table userdata | tail -1'
echo "== lock screen of the user 0"
sh_root 'dumpsys lock_settings | grep -E "CredentialType|SID:" | head -2; ls -l /data/system_de/0/spblob | tail -n +2 | tr -s " " | cut -d" " -f5,8'
