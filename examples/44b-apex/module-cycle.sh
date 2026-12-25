#!/bin/bash
# module-cycle.sh - on the second virtual device: a module that is refused, a module that is
# replaced while the system runs, a staged installation, and a rollback. About 2 minutes.
#
# Usage: ./make-apex.sh; ./module-cycle.sh        (not a part of "make check": it restarts)
#
# The device starts from its original disks, and gets them back at the end.
set -uo pipefail
cd "$(dirname "$0")" || exit 1
export CVD_NUM=2 CVD_MEM=${CVD_MEM:-3072} CVD_CPUS=${CVD_CPUS:-3}
. ../lib.sh
exec 9>"$AA_WORK/cvd2.lock"; flock 9        # one user of the second device at a time
cvd=../cuttlefish/cvd.sh
name=com.android.tzdata
[ -f "$AA_WORK/apex/$name-2.apex" ] || { echo "first: ./make-apex.sh"; exit 1; }
trap '$cvd stop; $cvd start --noresume; $cvd stop' EXIT

# on COMMAND: run it as root on the second device
on() { $cvd sh "$1" 2>&1 | tr -d '\r'; }
# restart: reboot, and wait for the end of the start
restart() {
    local i
    $cvd adb reboot; sleep 8
    for i in $(seq 180); do
        [ "$(on 'getprop sys.boot_completed')" = 1 ] && break
        sleep 1
    done
}
# state: version, content, and mount of the module
state() {
    on "pm list packages --apex-only --show-versioncode $name; cat /apex/$name/etc/opal.txt 2>&1
        grep ' /apex/$name ' /proc/mounts; dmctl table \$(dmctl list devices | grep $name | cut -d' ' -f1) 2>/dev/null
        ls /data/apex/active /data/apex/images /metadata/apex/images; cat /metadata/apex/images/active"
}

$cvd start --noresume || exit 1
mkdir -p "$AA_WORK/cvd/push"
for file in $name-2 corrupt other-key; do push "$AA_WORK/apex/$file.apex"; done
echo "== before"; before=$(state); echo "$before"
expect "the module of the factory is active" "versionCode:372899999" "$before"

# [snippet:refused]
echo "== two bad modules"
answer=$(on "pm install --apex --staged $T/other-key.apex"); echo "$answer"
expect "an unknown key is refused" "public key doesn't match" "$answer"
answer=$(on "pm install --apex --staged $T/corrupt.apex"); echo "$answer"
expect "a changed byte is refused" "corrupted" "$answer"
on 'logcat -d -b all -s apexd | tail -5'
answer=$(on "pm install --apex --non-staged $T/$name-2.apex"); echo "$answer"
expect "this module needs a restart" "does not support non-staged" "$answer"
# [/snippet]

# [snippet:staged]
echo "== staged installation, with rollback"
answer=$(on "pm install --apex --staged --enable-rollback $T/$name-2.apex"); echo "$answer"
expect "the session waits for a restart" "Reboot device to apply" "$answer"
on 'pm list staged-sessions; ls -R /data/app-staging /data/apex /metadata/apex'
restart
after=$(state); echo "$after"
expect "version 2 is active" "versionCode:372900000" "$after"
expect "its content is visible" "^opal: time zones, version 2" "$after"
on 'dmesg | grep -iE "apexd.*(session|activated [0-9]|duration|mapp|tzdata@)"; dumpsys rollback; pm list staged-sessions'
# [/snippet]

# [snippet:rollback]
echo "== rollback"
answer=$(on "pm rollback-app $name"); echo "$answer"
restart
after=$(state); echo "$after"
expect "the version of the factory is back" "versionCode:372899999" "$after"
on 'dumpsys rollback; dmesg | grep -iE "apexd.*(session|activated [0-9])"'
# [/snippet]

echo "== replaced while the system runs (forced: only for tests)"
answer=$(on "pm install --apex --force-non-staged $T/$name-2.apex"); echo "$answer"
after=$(state); echo "$after"
expect "version 2 is active without a restart" "versionCode:372900000" "$after"
on 'logcat -d -b all -s apexd | tail -30'
finish
