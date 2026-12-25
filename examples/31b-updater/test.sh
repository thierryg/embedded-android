#!/bin/bash
# test.sh - a complete update, from the offer to the first boot on the other slot, driven by scripts.
#
# It runs on the second virtual device (or another one: CVD_NUM=3), because it writes the inactive slot and restarts.
# The package updates a few small partitions with their own content: the result is the same
# system, but it runs from the other slot.
cd "$(dirname "$0")" && . ../lib.sh
[ -z "${AA_ADB:-}" ] || { echo "31b-updater: SKIP, only on Cuttlefish"; exit 0; }
need_device
export CVD_NUM=${CVD_NUM:-2} CVD_MEM=${CVD_MEM:-3072} CVD_CPUS=${CVD_CPUS:-3}
package=${OTA_PACKAGE:-$AA_WORK/ota/full.zip}
[ -f "$package" ] || make -s -C ../44-ota packages || exit 1
make -s -C ../44-ota bin/serve || exit 1
CVD=../cuttlefish/cvd.sh app=org.example.opal.updater share=$AA_WORK/cvd/push url=http://127.0.0.1

# The Python and bash versions of the tool give the same description.
mkdir -p "$share"
now=$(date +%s)
./make-release.py "$package" $url:8094/package.zip version=17.4.2 timestamp="$now" \
    notes="Security fixes of December." > "$share/release.json"
expect "make-release.py and make-release.sh agree" "^same$" "$(./make-release.sh "$package" \
    $url:8094/package.zip version=17.4.2 timestamp="$now" notes="Security fixes of December." |
    cmp - "$share/release.json" && echo same)"
sed 's/"device": "/&other_/' "$share/release.json" > "$share/other.json"
sed 's/"timestamp": .*/"timestamp": 1600000000,/' "$share/release.json" > "$share/old.json"
sed 's/FILE_HASH=..../FILE_HASH=AAAA/; s/:8094/:8089/' "$share/release.json" > "$share/damaged.json"

exec 9>"$AA_WORK/cvd$CVD_NUM.lock"
flock 9     # one user of the second device at a time
"$CVD" start 9>&- || exit 1
trap '"$CVD" stop >/dev/null' EXIT

# serve PORT FILE [KB/S]: a web server beside the device; it stops with the container
serve() { docker exec -d -w "$share" "$AA_CVD$CVD_NUM" sh -c "./serve $* >> serve-$1.log 2>&1"; }
# tell ACTION [EXTRAS]: send a command, print the state
tell() { sh_user "am broadcast -n $app/.CommandReceiver -a $*" | sed -n 's/.*data="\(.*\)"$/\1/p'; }
# wait_state PATTERN SECONDS: poll the state until it matches
wait_state() {
    local i state
    for ((i = 0; i < $2 * 2; i++)); do
        state=$(tell STATE)
        grep -qE "$1" <<<"$state" && break
        sleep 0.5
    done
    echo "$state"
}
# offer FILE: ask the application to read this description
offer() { tell CHECK --es url $url:$1 >/dev/null; wait_state "state=(IDLE|AVAILABLE)" 15; }
slot() { sh_user getprop ro.boot.slot_suffix; }

cp ../44-ota/bin/serve "$package" "$share/"; mv "$share/$(basename "$package")" "$share/package.zip"
rm -f "$share"/serve-*.log
port=8090
for file in release other old damaged; do serve $port $file.json; port=$((port + 1)); done
serve 8089 package.zip 1500
serve 8094 package.zip 300      # slow, to have the time to pause at the right moment
for port in 8089 8090 8091 8092 8093 8094; do adb reverse tcp:$port tcp:$port >/dev/null; done

install_apk bin/opalupdater.apk
sh_user "am start -W -n $app/.MainActivity" >/dev/null
expect "the updater has the SELinux domain system_app" "u:r:system_app" "$(sh_user "ps -AZ | grep $app")"

echo "--- offers that must be refused"
expect "for another device" "state=IDLE .*made for other_" "$(offer 8091)"
expect "older than the system" "state=IDLE .*up to date" "$(offer 8092)"
offer 8093 >/dev/null; tell APPLY >/dev/null
expect "damaged on the way" "state=FAILED .*error" "$(wait_state "state=FAILED" 40)"
tell DISCARD >/dev/null

echo "--- a good offer"
before=$(slot)
expect "it is presented" "state=AVAILABLE .*release=17.4.2" "$(offer 8090)"
tell APPLY >/dev/null
# update_engine continues after the last complete operation, and the first one is 90% of this package.
wait_state "percent=9[1-9]" 60
state=$(tell PAUSE); echo "$state"
expect "pause" "state=PAUSED" "$state"
tell APPLY >/dev/null
sleep 0.5
sh_root "kill -9 \$(pidof $app)"
state=$(tell STATE); echo "$state"
state=$(wait_state "state=(INSTALLING|REBOOT_NEEDED)" 10); echo "$state"
expect "a new process finds the update again" "state=(INSTALLING|REBOOT_NEEDED)" "$state"
state=$(wait_state "state=REBOOT_NEEDED" 90); echo "$state"
expect "update_engine has finished" "state=REBOOT_NEEDED" "$state"
grep "^206" "$share/serve-8094.log"
first=$(sed -n 's/^206 bytes \([0-9]*\)-.*/\1/p' "$share/serve-8094.log" | head -1)
last=$(sed -n 's/^206 bytes \([0-9]*\)-.*/\1/p' "$share/serve-8094.log" | sort -n | tail -1)
[ "$((last - first))" -gt 6000000 ] && ok "after the pause, the first 6 MB are not sent again" ||
    ko "the second download starts at $last, the first one at $first"
expect "the framework knows it" "WAITING_REBOOT|status=5" "$(sh_root "dumpsys notification 2>/dev/null | grep -m1 'channel=updates'; dumpsys system_update 2>/dev/null" | sed 's/.*updates.*/status=5/')"

echo "--- restart"
tell REBOOT >/dev/null
sleep 8
until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do
    "$CVD" adb connect 127.0.0.1:$((6519 + CVD_NUM)) >/dev/null 2>&1; sleep 1
done
echo "slot $before, then $(slot)"
[ "$before" != "$(slot)" ] && ok "the device runs from the other slot" || ko "same slot: $before"
expect "the reason of the restart" "reboot,ota" "$(sh_root getprop sys.boot.reason)"
state=$(wait_state "installed" 15); echo "$state"
expect "the updater has judged the result at boot" "state=IDLE .*17.4.2 installed" "$state"
# The command STATE may have started the process before the broadcast of the boot arrived.
for ((i = 0; i < 60; i++)); do
    job=$(sh_root "dumpsys jobscheduler $app 2>/dev/null | grep -m1 'JOB .*CheckJob'")
    [ -z "$job" ] || break
    sleep 1
done
expect "the daily check is planned" "$app/.CheckJob" "$job"
sh_user "logcat -d -s OpalUpdater" | tail -15 | cut -c1-150
finish
