#!/bin/bash
# up1.sh - test an updater application against a local release server, with screenshot and scheduled job
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $REPO/examples/31b-updater; . ../lib.sh
app=org.example.opal.updater share=$AA_WORK/cvd/push
tell() { sh_user "am broadcast -n $app/.CommandReceiver -a $*" | sed -n 's/.*data="\(.*\)"$/\1/p'; }
./make-release.py $AA_WORK/ota/full.zip http://127.0.0.1:8189/package.zip version=17.4.2 timestamp=$(date +%s) notes="Security fixes of December 2026.
Better reception in areas with a weak signal." > $share/L_release.json
cp ../44-ota/bin/serve $share/L_serve
docker exec -d -w $share android-cvd ./L_serve 8190 L_release.json
adb reverse tcp:8190 tcp:8190 >/dev/null
install_apk bin/opalupdater.apk | tail -1
sh_user "am start -W -n $app/.MainActivity" | grep -E "Status|Total"
tell CHECK --es url http://127.0.0.1:8190; sleep 2; tell STATE
adb exec-out screencap -p > $AA_WORK/L/up.png
sh_user "ps -AZ | grep $app; logcat -d -s OpalUpdater AndroidRuntime:E | tail -6"
sh_root "dumpsys jobscheduler $app | grep -m2 CheckJob; dumpsys notification | grep -m2 -i 'channel=updates\|opal.updater'"
tell DISCARD
sh_user "pm uninstall $app; input keyevent HOME"; adb reverse --remove tcp:8190; docker exec android-cvd pkill -x L_serve; rm $share/L_*
