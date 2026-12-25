#!/bin/bash
# test.sh - create a key with a challenge, then read its certificates in two ways.
cd "$(dirname "$0")" && . ../lib.sh
need_device
app=org.example.opal.attest
expect "the application is installed" "Success" "$(install_apk bin/opalattest.apk)"
trap 'sh_user pm uninstall $app >/dev/null' EXIT
mkdir -p "$AA_WORK/attest"; chain=$AA_WORK/attest/chain.txt
challenge=opal-$RANDOM$RANDOM
sh_user "am instrument -w -e challenge $challenge $app/.Main" > "$chain"
grep -E '^(generated|security|the bytes|ECDSA|AES)' "$chain"
expect "the application cannot read the private key" "private key: null" "$(cat "$chain")"

text=$(python3 attest.py "$chain")
[ "$text" = "$(./attest.sh "$chain")" ] && ok "attest.py = attest.sh" || ko "attest.py and attest.sh differ"
expect "each certificate signs the previous one" "valid up to the last" "$text"
expect "the challenge is ours: not an old certificate" "^challenge: $challenge$" "$text"
expect "Keystore names the application" "application +$app, version 0" "$text"
expect "the key was generated in the device" "origin +generated in the device" "$text"
expect "the digest is the one of the bootloader" "digest $(sh_user getprop ro.boot.vbmeta.digest)$" "$text"

# A chain in which one character of the first certificate changes
awk '/BEGIN/ && !n++ { print; getline; getline; $0 = substr($0, 1, 20) (substr($0, 21, 1) == "A" ? "B" : "A") substr($0, 22) } 1' \
    "$chain" > "$AA_WORK/attest/changed.txt"
expect "a changed certificate is refused" "signatures: WRONG" "$(./attest.sh "$AA_WORK/attest/changed.txt" 2>&1)"

sh_user "am instrument -w -e algorithm ML-DSA-65 $app/.Main" > "$AA_WORK/attest/mldsa.txt"
expect "KeyMint 5 signs with ML-DSA" "algorithm +ML-DSA" "$(./attest.py "$AA_WORK/attest/mldsa.txt")"
expect "no StrongBox on this device" "StrongBoxUnavailable|security level: StrongBox" \
    "$(sh_user "am instrument -w -e strongbox true $app/.Main")"
finish
