#!/bin/bash
# test.sh - the keys of the storage are where the chapter says, and none is readable.
cd "$(dirname "$0")" && . ../lib.sh
need_device
facts=$(./key-files.sh)
expect "KeyMint protects the key of the metadata" "metadata_encryption/key: 92 bytes, encrypted by KeyMint" "$facts"
expect "and the key of the user 0 that is available at boot" "user_keys/de/0: .* KeyMint" "$facts"
expect "the synthetic password protects the other one" "user_keys/ce/0/current: .* synthetic password" "$facts"
expect "all the partition is encrypted" "default-key, aes-xts-plain64" "$facts"
expect "the shell of adb cannot read them" "Permission denied" \
    "$(sh_user 'cat /data/misc/vold/user_keys/de/0/encrypted_key 2>&1')"
finish
