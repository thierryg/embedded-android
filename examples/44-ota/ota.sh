#!/bin/bash
# ota.sh - apply an A/B package to a device, the way an updater application does.
#
# Usage: ota.sh show PACKAGE              where the payload is in the package, and its properties
#        ota.sh check PACKAGE             ask the device if it accepts the payload; writes nothing
#        ota.sh apply PACKAGE             copy the package to the device and apply it
#        ota.sh stream PACKAGE [KB/S]     apply it while the device reads it from this machine
#        ota.sh state                     slots, snapshots and merge
#        ota.sh cancel                    forget an update that has not booted yet
#
# The device must be a userdebug build (update_engine_client needs root). A real updater calls
# android.os.UpdateEngine.applyPayload() with the same four values: URL, offset, size, headers.
# The variable CVD_NUM chooses the virtual device, AA_ADB=adb a device connected to this machine.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$here/../lib.sh"
port=${OTA_PORT:-8088}
client() { sh_root "update_engine_client $* 2>&1"; }
# bytes FILE OFFSET COUNT: a part of a file
bytes() { tail -c +$(($2 + 1)) "$1" | head -c "$3" || true; }

# [snippet:locate]
# locate PACKAGE: sets offset and size (of payload.bin in the archive) and headers
locate() {
    local at=0 head size_name size_extra name
    size=0
    while :; do     # the local headers of the archive: payload.bin is stored, not compressed
        head=$(bytes "$1" $at 30 | xxd -p -c 30)
        [ "${head:0:8}" = 504b0304 ] || { echo "no payload.bin in $1" >&2; exit 1; }
        size=$((16#${head:42:2}${head:40:2}${head:38:2}${head:36:2}))
        size_name=$((16#${head:54:2}${head:52:2})) size_extra=$((16#${head:58:2}${head:56:2}))
        name=$(bytes "$1" $((at + 30)) $size_name)
        offset=$((at + 30 + size_name + size_extra))
        [ "$name" != payload.bin ] || break
        at=$((offset + size))
    done
    headers=$(unzip -p "$1" payload_properties.txt)
}
# [/snippet]

# to_device FILE NAME: copy a file where update_engine may read it
to_device() {
    push "$1" "$2"
    sh_root "mv $T/$2 /data/ota_package/$2; chown system:cache /data/ota_package/$2;
             chmod 660 /data/ota_package/$2; restorecon /data/ota_package/$2 2>/dev/null"
}

# [snippet:update]
# update URL: what UpdateEngine.applyPayload(url, offset, size, headers) does
update() {
    sh_root "update_engine_client --update --follow --payload=$1 --offset=$offset --size=$size \
             --headers=\"$headers
\" 2>&1"
}
# [/snippet]

case "${1:-}:$#" in
show:2)
    locate "$2"
    echo "payload.bin: offset $offset, size $size"
    echo "$headers" ;;
check:2)
    locate "$2"
    # header, manifest and signature of the manifest: a few kilobytes at the start of the payload
    metadata=$(sed -n 's/^METADATA_SIZE=//p' <<<"$headers")
    signature=$((16#$(bytes "$2" $((offset + 20)) 4 | xxd -p)))
    tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
    bytes "$2" $offset $((metadata + signature)) > "$tmp"
    to_device "$tmp" aa-metadata
    before=$(sh_root "dmctl list devices" | awk '/_ota / { print $1 }')
    client --verify --metadata=/data/ota_package/aa-metadata | sed 's/^.*\] //'
    sh_root "rm -f /data/ota_package/aa-metadata"
    # update_engine leaves the source partitions mapped, for the update that usually follows
    for name in $(sh_root "dmctl list devices" | awk '/_ota / { print $1 }'); do
        grep -qx "$name" <<<"$before" || sh_root "dmctl delete $name"
    done ;;
apply:2)
    locate "$2"
    to_device "$2" aa-package.zip
    update file:///data/ota_package/aa-package.zip
    sh_root "rm -f /data/ota_package/aa-package.zip" ;;
stream:2 | stream:3)
    locate "$2"
    make -s -C "$here" bin/serve
    if [ -n "${AA_ADB:-}" ]; then
        "$here/bin/serve" $port "$2" ${3:-} & server=$!
        trap 'kill $server; "$AA_ADB" reverse --remove tcp:'$port EXIT
    else    # adb runs in the container of the virtual device: the server must be there too
        mkdir -p "$AA_WORK/cvd/push"
        cp "$here/bin/serve" "$AA_WORK/cvd/push/serve"
        ln -f "$2" "$AA_WORK/cvd/push/aa-stream.zip" 2>/dev/null || cp "$2" "$AA_WORK/cvd/push/aa-stream.zip"
        container=$AA_CVD; [ "${CVD_NUM:-1}" = 1 ] || container=$AA_CVD$CVD_NUM
        docker exec -u "$(id -u)" -w "$AA_WORK/cvd/push" "$container" ./serve $port aa-stream.zip ${3:-} &
        trap 'docker exec "$container" pkill -x serve; adb reverse --remove tcp:'$port'; rm -f "$AA_WORK/cvd/push/aa-stream.zip"' EXIT
    fi
    adb reverse tcp:$port tcp:$port >/dev/null
    update http://127.0.0.1:$port/package.zip ;;
state:1)
    sh_root 'echo "running slot        $(getprop ro.boot.slot_suffix)"
        echo "slot for next boot  $(bootctl get-suffix $(bootctl get-active-boot-slot))"
        for slot in 0 1; do
            bootctl is-slot-bootable $slot >/dev/null && b=bootable || b=unbootable
            bootctl is-slot-marked-successful $slot >/dev/null && s=successful || s="not successful"
            echo "slot $(bootctl get-suffix $slot)             $b, $s"
        done
        echo "merge status        $(bootctl get-snapshot-merge-status)"
        snapshotctl dump 2>/dev/null | grep -E "^(Update state|Using (snapuserd|userspace|XOR)|Boot ind|Merge)"' ;;
cancel:1)
    client --cancel | sed 's/^.*\] //' || true
    client --reset_status | sed 's/^.*\] //' || true
    sh_root "snapshotctl cancel 2>&1" || true ;;
*) sed -n '4,9p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 1 ;;
esac
