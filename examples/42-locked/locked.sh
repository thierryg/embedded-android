#!/bin/bash
# locked.sh - on the second virtual device: a PIN, wrong tries, and the disk before the first unlock.
#
# Usage: locked.sh        about 2 minutes (not a part of "make check": it sets a PIN and restarts)
#
# The original disks come back at the end.
set -uo pipefail
cd "$(dirname "$0")" || exit 1
export CVD_NUM=2 CVD_MEM=${CVD_MEM:-3072} CVD_CPUS=${CVD_CPUS:-3}
. ../lib.sh
exec 9>"$AA_WORK/cvd2.lock"; flock 9        # one user of the second device at a time
cvd=../cuttlefish/cvd.sh app=com.android.settings
trap '$cvd stop; $cvd start --noresume; $cvd stop' EXIT
# on COMMAND: run it as root on the second device
on() { $cvd sh "$1" 2>&1 | tr -d '\r'; }
# state: is the user unlocked, and what is visible of its two kinds of storage?
state() {
    on "am get-started-user-state 0
        echo \"DE: \$(ls /data/user_de/0 | head -3 | tr '\n' ' ')\"
        echo \"CE: \$(ls /data/user/0 | head -3 | tr '\n' ' ')\"
        ls -d /data/user/0/$app"
}
$cvd start --noresume || exit 1
state
# [snippet:tries]
on 'locksettings set-pin 7391; ls -l /data/system_de/0/spblob | tail -n +2 | tr -s " " | cut -d" " -f5,8
    for pin in 1111 1111 2222 3333 4444 5555 6666 7391; do
        echo "$pin: $(locksettings verify --old $pin 2>&1 | head -1)"
    done'
# [/snippet]
on 'sleep 62; echo "7391 after a minute: $(locksettings verify --old 7391)"; reboot' >&2 | tail -3
sleep 15
for i in $(seq 40); do
    [ "$($cvd adb shell getprop ro.crypto.state 2>/dev/null | tr -d '\r')" = encrypted ] &&
        [ "$($cvd adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break
    sleep 2
done
sleep 5
echo "== after a restart, before the first unlock"
locked=$(state); echo "$locked"
expect "the user is locked" "RUNNING_LOCKED" "$locked"
expect "the names of the files are encrypted" "$app: No such file" "$locked"
on 'dumpsys lock_settings | grep -E "CredentialType|SID:" | head -2; logcat -d -b all | grep -c LockedBootCompleted'
# [snippet:unlock]
on 'locksettings verify --old 7391'
# [/snippet]
sleep 5
unlocked=$(state); echo "$unlocked"
finish
