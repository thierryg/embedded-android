#!/bin/bash
# signer.sh - a payload signer: ota_from_target_files calls it instead of "openssl pkeyutl", so that
# the machine that makes the packages never sees the private key.
#
# Usage: signer.sh --keys DIRECTORY --key NAME -in FILE -out FILE
#
# FILE contains a SHA-256 digest of 32 bytes, nothing else: the payload itself is not sent. A real
# product replaces the command openssl below by a call to its signing service, or by a token:
#   openssl pkeyutl -sign -engine pkcs11 -keyform engine -inkey "pkcs11:object=NAME" ...
set -euo pipefail
while [ $# -gt 1 ]; do
    case $1 in
    --keys) keys=$2 ;;
    --key) key=$2 ;;
    -in) digest=$2 ;;
    -out) signature=$2 ;;
    esac
    shift 2
done
[ "$(stat -c %s "$digest")" = 32 ] || { echo "signer: not a SHA-256 digest" >&2; exit 1; }
openssl pkeyutl -sign -keyform DER -inkey "$keys/$key.pk8" \
    -pkeyopt rsa_padding_mode:pkcs1 -pkeyopt digest:sha256 -in "$digest" -out "$signature"
# An audit trail: who signed what, and when. Here: the date, the key, the digest.
echo "$(date -u +%FT%TZ) $key $(od -An -tx1 -w32 "$digest" | tr -d ' ')" >> "$keys/journal"
