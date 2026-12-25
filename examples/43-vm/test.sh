#!/bin/bash
# test.sh - the payload is a normal library in a normal APK; the device can start virtual machines.
# The machines are started by microdroid.sh, on the second device.
cd "$(dirname "$0")" && . ../lib.sh
names=$(unzip -Z1 bin/opalvault.apk)
expect "the payload is in the APK" "^lib/x86_64/libopalvault.so$" "$names"
work=$(mktemp -d); trap 'rm -r "$work"' EXIT
unzip -q -d "$work" bin/opalvault.apk 'lib/*'
symbols=$(readelf -W --dyn-syms "$work/lib/x86_64/libopalvault.so")
expect "it exports the entry point of Microdroid" "GLOBAL +DEFAULT +[0-9]+ AVmPayload_main" "$symbols"
expect "it uses the secret of the instance" "UND AVmPayload_getVmInstanceSecret" "$symbols"
expect "libvm_payload.so comes from the machine, not from the APK" "NEEDED.*libvm_payload.so" \
    "$(readelf -d "$work/lib/x86_64/libopalvault.so"; echo "$names" | grep -c libvm_payload | sed 's/^1/ko/')"
need_device
facts=$(./vm-facts.sh)
expect "Microdroid is in the module" "fs/microdroid.img" "$facts"
expect "the hypervisor is announced" "ro.boot.hypervisor" "$facts"
finish
