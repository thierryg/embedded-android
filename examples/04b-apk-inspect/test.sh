#!/bin/bash
# test.sh - read the samples with both programs, compare with the tools of the SDK, then change
# the signing block and see what Android accepts.
cd "$(dirname "$0")" && . ../lib.sh
aapt2() { LD_LIBRARY_PATH=$AA_WORK/tools/lib64 "$AA_WORK/tools/bin/aapt2" "$@"; }
library=../04b-shared-library/bin/greeting-library-1.apk    # optional: a table with the package 0

while read -r command file argument; do
    [ -f "$file" ] || continue
    ./apkmap.py $command $file $argument > bin/py.txt
    if ./apkmap.sh $command $file $argument | diff - bin/py.txt >/dev/null; then ok "apkmap.sh = apkmap.py $command $file $argument"
    else ko "apkmap.sh differs: $command $file $argument"; fi
done <<END
layout bin/sample.apk
layout bin/compact.apk
block bin/sample.apk
block bin/hybrid.apk
block bin/compact.apk
table bin/sample.apk
table bin/compact.apk
table $library
values bin/sample.apk
values bin/compact.apk
values bin/sample.apk 0x7f050000
values $library
xml bin/sample.apk AndroidManifest.xml
xml bin/sample.apk res/layout/main.xml
idsig bin/sample.apk
END
./apkmap.py layout bin/sample.apk
expect "nothing is misaligned" "^0$" "$(./apkmap.py layout bin/sample.apk | grep -c BAD)"

# the same content, whatever the encoding, and the same number of values as aapt2
strip() { ./apkmap.py values "$1" | sed 's/^ *[0-9]* [a-z]* *//'; }
[ "$(strip bin/sample.apk)" = "$(strip bin/compact.apk)" ] && ok "the compact table has the same values" || ko "values differ"
expect "aapt2 finds the same number of values" "^$(aapt2 dump resources bin/sample.apk | grep -c '^      (')$" \
    "$(./apkmap.py values bin/sample.apk | grep -c '^0x')"
expect "the hash tree of the v4 signature is right" "matches the file" "$(./apkmap.py idsig bin/sample.apk)"
cp bin/sample.apk bin/changed.apk; cp bin/sample.apk.idsig bin/changed.apk.idsig
printf '\xff' | dd of=bin/changed.apk bs=1 seek=8000 conv=notrunc status=none
expect "one changed byte changes the root" "WRONG" "$(./apkmap.py idsig bin/changed.apk)"

need_device
P=org.example.sample
trap 'sh_user "pm uninstall $P; rm -f $T/*.apk" >/dev/null 2>&1' EXIT
# try FILE: install bin/FILE and print the answer and the signers
try() {
    out=$(install_apk "bin/$1"); echo "$1: $(cut -c1-300 <<<"$out")"
    signers=$(sh_user "dumpsys package $P" | grep -m1 -o 'signatures:.*' | sed -E 's/([0-9A-F]{8})[0-9A-F]{56}/\1.../g'); echo "    $signers"
}
certificate() { ./apkmap.py block "$1" | grep -A9 "$2" | grep -m1 certificate | sed 's/.*SHA-256 //' | tr a-f A-F | cut -c1-8; }

try sample.apk
expect "Android uses the rotated key, of scheme v3.1" "signatures:\[$(certificate bin/sample.apk 'v3\.1')" "$signers"
sh_user "pm uninstall $P" >/dev/null
# [snippet:tamper]
# The signing block is not covered by the digest of the content: its IDs can be changed.
# hide FILE BYTES RESULT: change the first byte of an ID, given as a regular expression, so that
# Android ignores the pair, as an old version would
hide() {
    local at
    at=$(LC_ALL=C grep -obUaP "$2" "bin/$1" | head -1 | cut -d: -f1)
    cp "bin/$1" "bin/$3"
    printf '\x00' | dd of="bin/$3" bs=1 seek="$at" conv=notrunc status=none
}
hide sample.apk '\x61\xad\x93\x1b' no-v31.apk
try no-v31.apk
expect "without v3.1: the signer of v3 stops at SDK 32" "NO_CERTIFICATES.*No signers found" "$out"
hide hybrid.apk '\x9f\xc8\xe1\x70' no-v32.apk
try no-v32.apk
expect "without v3.2: a signed attribute of v3 says that it is missing" "NO_CERTIFICATES" "$out"
# The padding is a pair with no signature: whoever has the file can write in it.
cp bin/sample.apk bin/noted.apk
at=$(LC_ALL=C grep -obUaP '\x77\x65\x72\x42' bin/noted.apk | head -1 | cut -d: -f1)
printf 'a note that nobody signed' |
    dd of=bin/noted.apk bs=1 seek=$((at + 100)) conv=notrunc status=none
try noted.apk
expect "but a changed padding is accepted" "Success" "$out"
# [/snippet]
sh_user "pm uninstall $P" >/dev/null
try hybrid.apk
expect "hybrid: the current signer is the post-quantum key" "past signatures:\[[^,]*, [^,]*, [^,]*\]" "$signers"
finish
