#!/bin/bash
# test.sh - give a policy to the manager, restart Android, and look at what has happened alone.
#
# It runs on the second virtual device (or another one: CVD_NUM=3), because it restarts it.
cd "$(dirname "$0")" && . ../lib.sh
[ -z "${AA_ADB:-}" ] || { echo "31b-appmanager: SKIP, only on Cuttlefish"; exit 0; }
need_device
export CVD_NUM=${CVD_NUM:-2} CVD_MEM=${CVD_MEM:-3072} CVD_CPUS=${CVD_CPUS:-3}
CVD=../cuttlefish/cvd.sh app=org.example.opal.apps
# The guests of the policy: the application of 04-app, to install; one to remove; two of the image.
required=org.example.journal forbidden=org.example.opal.power disabled=com.android.calendar suspended=com.android.deskclock
make -s -C ../04-app || exit 1
make -s -C ../28-power bin/opalpower.apk || exit 1

exec 9>"$AA_WORK/cvd$CVD_NUM.lock"
flock 9     # one user of the second device at a time
"$CVD" start 9>&- || exit 1
trap '"$CVD" stop >/dev/null' EXIT

# tell ACTION: send a command, print its result
tell() { sh_user "am broadcast -n $app/.CommandReceiver -a $1" | sed -n 's/.*data="\(.*\)"$/\1/p'; }
# to_app FILE NAME: write a file in the private directory of the manager
to_app() {
    push "$1" opal_file
    sh_root "d=/data/user/0/$app/files; mkdir -p \$d/repository; cp $T/opal_file \$d/$2
             chown -R \$(stat -c %u:%g /data/user/0/$app) \$d; restorecon -R \$d; rm $T/opal_file"
}
sum=$(sha256sum ../04-app/bin/journal.apk | cut -d' ' -f1)
cat > bin/policy.json <<J
{ "showAtBoot": true, "apps": [
  { "package": "$required", "rule": "required", "version": 1, "source": "journal.apk", "sha256": "$sum", "autostart": true },
  { "package": "$forbidden", "rule": "forbidden" },
  { "package": "$disabled", "rule": "disabled" },
  { "package": "$suspended", "rule": "suspended" } ] }
J
state_of() { sh_user "dumpsys package $1 | grep -m1 'User 0:'"; }

install_apk bin/opalapps.apk
install_apk ../28-power/bin/opalpower.apk
to_app bin/policy.json policy.json
to_app ../04-app/bin/journal.apk repository/journal.apk
plan=$(tell PLAN); echo "$plan"
expect "the plan, before anything happens" \
    "INSTALL $required, UNINSTALL $forbidden, DISABLE $disabled, SUSPEND $suspended" "$plan"

# A package that has never been opened receives no broadcast: this is true for the manager too,
# except when it belongs to the image of the product.
sh_user "am start -W -n $app/.MainActivity; input keyevent HOME" >/dev/null
echo "--- restart: nobody touches the device"
# "adb reboot" talks to init: the framework would lose what it writes 10 s later, for example that the
# manager has been opened. "svc power" asks the framework, which saves its state first.
sh_user "svc power reboot"; sleep 8
until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do
    "$CVD" adb connect 127.0.0.1:$((6519 + CVD_NUM)) >/dev/null 2>&1; sleep 1
done
for _ in $(seq 60); do
    log=$(sh_user "logcat -d -s OpalApps ActivityTaskManager")
    grep -q "started: $required" <<<"$log" && break
    sleep 1
done
grep " OpalApps" <<<"$log" | cut -c1-140
expect "the manager is shown at boot" "START .*$app/.MainActivity|shown at boot" "$log"
expect "the required application is installed" "installed=true" "$(state_of $required)"
expect "and started after the boot" "started: $required" "$log"
expect "the forbidden one is gone" "^$" "$(sh_user "pm path $forbidden")"
expect "one is disabled" "enabled=3" "$(state_of $disabled)"
expect "one is suspended" "suspended=true" "$(state_of $suspended)"
expect "the plan is now empty" '^\[\]$' "$(tell PLAN)"

echo "--- somebody installs the forbidden application again"
install_apk ../28-power/bin/opalpower.apk >/dev/null
for _ in $(seq 20); do [ -z "$(sh_user "pm path $forbidden")" ] && break; sleep 0.5; done
expect "the manager removes it at once" "^$" "$(sh_user "pm path $forbidden")"

echo "--- a wrong file in the repository"
sh_user "pm uninstall $required" >/dev/null
to_app ../28-power/bin/opalpower.apk repository/journal.apk
tell RECONCILE
for _ in $(seq 20); do
    log=$(sh_user "logcat -d -s OpalApps | tail -4")
    grep -q "failed: INSTALL" <<<"$log" && break
    sleep 1
done
expect "the file is refused, with the reason in the log" "failed: INSTALL $required: SHA-256 is" "$log"
expect "and the plan stays" "INSTALL $required" "$(tell PLAN)"
finish
