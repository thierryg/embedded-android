#!/bin/bash
# am1.sh - test an application manager with a policy file that suspends and requires packages
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $REPO/examples/31b-appmanager; . ../lib.sh
app=org.example.opal.apps
tell() { sh_user "am broadcast -n $app/.CommandReceiver -a $1" | sed -n 's/.*data="\(.*\)"$/\1/p'; }
to_app() { push "$1" opal_file; sh_root "d=/data/user/0/$app/files; mkdir -p \$d/repository; cp $T/opal_file \$d/$2; chown -R \$(stat -c %u:%g /data/user/0/$app) \$d; restorecon -R \$d; rm $T/opal_file"; }
install_apk bin/opalapps.apk
mkdir -p $AA_WORK/L; cat > $AA_WORK/L/policy.json <<J
{ "showAtBoot": true, "apps": [ { "package": "com.android.calendar", "rule": "suspended" }, { "package": "org.example.none", "rule": "required", "source": "none.apk" } ] }
J
to_app $AA_WORK/L/policy.json policy.json
tell PLAN; sh_user "ps -AZ | grep $app"
sh_user "am start -W -n $app/.MainActivity" | grep -E "Status|Total"; sleep 2; adb exec-out screencap -p > $AA_WORK/L/am.png
tell RECONCILE; tell REPORT
sh_user "logcat -d -s OpalApps AndroidRuntime | tail -8"
sh_user "dumpsys package com.android.calendar | grep -m1 'User 0'; pm unsuspend com.android.calendar; pm uninstall $app"
