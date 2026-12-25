#!/bin/bash
# session on the second device: kiosk, fabricated overlay, boot animation
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; P=$REPO
cd $P/examples/31-kiosk && . ../lib.sh
export CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
cvd=../cuttlefish/cvd.sh
trap '$cvd stop >/dev/null' EXIT
reboot_device() {
    adb reboot; sleep 5
    for _ in $(seq 180); do [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 1; done
    adb root >/dev/null; sleep 2
}
shot() { adb exec-out screencap -p > $S/e/$1.png; }
$cvd start; adb root; sleep 2
echo "=== overlay"
sh_user "cmd overlay 2>&1 | grep -A22 fabricate | head -40"
sh_user "dumpsys deviceidle enabled; am get-standby-bucket com.android.camera2"
sh_user "cmd overlay fabricate --target android --name autopower android:bool/config_enableAutoPowerModes 0x12 0x1; cmd overlay list android | tail -8; cmd overlay enable --user 0 com.android.shell:autopower; cmd overlay list android | tail -3; cmd overlay lookup android android:bool/config_enableAutoPowerModes; cmd overlay dump com.android.shell:autopower | head -30; ls -l /data/resource-cache | tail -5; idmap2 dump --idmap-path /data/resource-cache/*autopower* 2>&1 | head"
sh_user "dumpsys deviceidle enabled"
adb disable-verity
echo "=== reboot"; reboot_device; adb remount 2>&1 | tail -1
sh_user "dumpsys deviceidle enabled; am get-standby-bucket com.android.camera2; am get-standby-bucket | head -5; dumpsys battery unplug; am set-standby-bucket com.android.camera2 rare; am get-standby-bucket com.android.camera2; dumpsys battery reset"
echo "=== bootanimation"
cp $P/examples/31-bootanimation/bin/a.zip $AA_WORK/cvd/push/bootanimation.zip
sh_user "mkdir -p /product/media"; adb push push/bootanimation.zip /product/media/bootanimation.zip; sh_user "chmod 644 /product/media/bootanimation.zip; ls -lZ /product/media; logcat -c"
sh_user "setprop service.bootanim.exit 0; start bootanim; sleep 2.5"; shot boot1; sh_user "sleep 1; dumpsys SurfaceFlinger --list | grep -i boot; setprop service.bootanim.exit 1; sleep 1; getprop init.svc.bootanim; logcat -d | grep -i bootanim | tail -20"
reboot_device
sh_user "logcat -d | grep -i 'bootanim' | tail -20; dmesg | grep -i bootanim | tail; cat /proc/uptime"
echo "=== kiosk"
install_apk bin/opalkiosk.apk
sh_user "dpm help" | head -60
sh_user "dpm set-device-owner org.example.opal.kiosk/.Admin; dpm list-owners; sleep 2; cmd package resolve-activity --brief -c android.intent.category.HOME -a android.intent.action.MAIN; input keyevent HOME; sleep 2; dumpsys activity activities | grep -i 'locktask\|topResumed'; logcat -d -s OpalKiosk"
shot kiosk
sh_user "input keyevent HOME; sleep 1; input keyevent BACK; sleep 1; am start -a android.settings.SETTINGS; sleep 1; dumpsys activity activities | grep -i 'topResumed'; cmd statusbar expand-notifications; sleep 1"
shot kiosk2
sh_user "dumpsys device_policy | head -90; dumpsys user | grep -i -A8 restrictions | head -40"
reboot_device
sh_user "dumpsys activity activities | grep -i 'mLockTaskModeState\|topResumed'; dpm remove-active-admin org.example.opal.kiosk/.Admin; dpm list-owners; dumpsys activity activities | grep -i 'mLockTaskModeState\|topResumed'"
echo "=== features"
sh_user "pm list features | wc -l; cmd device_config list 2>/dev/null | wc -l; settings list global | wc -l; settings list secure | wc -l; settings list system | wc -l"
echo "=== locale and zone"
sh_user "getprop persist.sys.locale; getprop persist.sys.timezone; settings get system system_locales; cmd locale 2>&1 | head -20; cmd time_zone_detector suggest_manual_time_zone 2>&1 | head -3; service call alarm 3 s16 Europe/Paris; getprop persist.sys.timezone; date"
echo "=== end"
