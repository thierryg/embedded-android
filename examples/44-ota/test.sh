#!/bin/bash
# test.sh - the server and the tools with an archive made here; the audit of the product directory
# opal; then, if a device runs, its audit, and with the packages the answers of update_engine.
# Nothing is installed: see README.md for that.
cd "$(dirname "$0")" && . ../lib.sh
tmp=$(mktemp -d)
port=8189
trap '[ -z "${server:-}" ] || kill $server 2>/dev/null; rm -rf "$tmp"' EXIT

# An archive with the form of a package: payload.bin is stored, the certificate is compressed.
head -c 300000 /dev/urandom > "$tmp/payload.bin"
seq 5000 > "$tmp/otacert"
echo "FILE_SIZE=300000" > "$tmp/payload_properties.txt"
(cd "$tmp" && zip -q -0 package.zip payload_properties.txt payload.bin && zip -q -9 package.zip otacert)
bin/serve $port "$tmp/package.zip" > "$tmp/log" & server=$!
sleep 0.3
url=http://127.0.0.1:$port/package.zip

expect "a request without range gets the whole file" "^200 $(stat -c %s "$tmp/package.zip")$" \
    "$(curl -s -o "$tmp/copy" -w '%{http_code} %{size_download}' $url)"
expect "a range gets a part" "^206 100$" "$(curl -s -r 1000-1099 -o "$tmp/part" -w '%{http_code} %{size_download}' $url)"
cmp -s "$tmp/part" <(tail -c +1001 "$tmp/package.zip" | head -c 100) && ok "it is the right part" || ko "wrong part"
expect "a range outside of the file is an error" "^416" "$(curl -s -r 9000000- -o /dev/null -w '%{http_code}' $url)"

expect "remote-zip.sh lists the members" "300000 payload.bin" "$(./remote-zip.sh list $url)"
./remote-zip.sh get $url "$tmp/out" '^(otacert|payload.bin)$' >/dev/null
cmp -s "$tmp/out/otacert" "$tmp/otacert" && cmp -s "$tmp/out/payload.bin" "$tmp/payload.bin" &&
    ok "remote-zip.sh extracts a stored and a compressed member" || ko "remote-zip.sh get"
shown=$(./ota.sh show "$tmp/package.zip")
offset=$(sed -n 's/^payload.bin: offset \([0-9]*\),.*/\1/p' <<<"$shown")
cmp -s "$tmp/payload.bin" <(tail -c +$((offset + 1)) "$tmp/package.zip" | head -c 300000) &&
    ok "ota.sh finds payload.bin in the package (offset $offset)" || ko "wrong offset: $shown"

# The audit: the Python and the bash version must print the same report.
same() { # same DESCRIPTION ARGUMENTS...: run both versions, leave the report in $report
    local what=$1; shift
    report=$(./ota-audit.sh "$@")
    [ "$report" = "$(python3 -B ota-audit.py "$@")" ] && ok "$what: same report in Python and bash" || ko "$what: reports differ"
}
opal=aosp/device/example/opal
same "audit of the product opal" product $opal
expect "nothing is missing in opal" " 0 warnings, 0 missing" "$report"
mkdir "$tmp/bad" && cp -r $opal/. "$tmp/bad"
sed -i 's/,checkpoint=fs//' "$tmp/bad/fstab.opal"
same "audit of a product with a mistake" product "$tmp/bad"
expect "the removed checkpoint is reported" "^WARNING .*checkpoint on /data" "$report"
if [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; then
    push ota-facts.sh aa-ota-facts
    sh_root "sh $T/aa-ota-facts 2>/dev/null; rm $T/aa-ota-facts" > "$tmp/facts"
    same "audit of the running device" facts "$tmp/facts"
    expect "the device is A/B with compressed snapshots" "^OK .*compressed snapshots: true" "$report"
fi

if [ -f "$AA_WORK/ota/incremental.zip" ] && [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; then
    expect "the device accepts the incremental package" "is applicable" "$(./ota.sh check "$AA_WORK/ota/incremental.zip")"
    [ ! -f "$AA_WORK/ota/signed-outside.zip" ] ||
        expect "and a package signed by an external program" "is applicable" "$(./ota.sh check "$AA_WORK/ota/signed-outside.zip")"
    [ ! -f "$AA_WORK/ota/other-key.zip" ] || {
        expect "it refuses a package made for another build" "not applicable" "$(./ota.sh check "$AA_WORK/ota/other-source.zip")"
        expect "it refuses a package signed by an unknown key" "SignatureMismatch" "$(./ota.sh check "$AA_WORK/ota/other-key.zip")"
    }
    expect "state of the slots" "running slot +_[ab]" "$(./ota.sh state)"
    expect "nothing stays mapped" "^0" "$(sh_root "dmctl list devices | grep -c _ota")"
else
    echo "     no packages (make packages) or no device: the rest is skipped"
fi
finish
