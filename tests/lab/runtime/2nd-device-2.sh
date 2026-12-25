#!/bin/bash
# 2nd-device-2.sh - computer: second device, filters on Settings, sizes, zygote client, real Watchdog kill
# watchdog_timeout_millis below is NOT the name of the setting (it is system_server_watchdog_timeout_ms): no effect, the delay stayed 180 s
# session 2 on the second device: compiler filters (time, size, start of an application), watchdog
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"; P=$REPO S=$LAB
export AA_WORK=$S/w CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
C=$P/examples/cuttlefish/cvd.sh; O=$S/w/build/d2
$C start > $O/start.txt 2>&1
R() { $C adb shell su root sh -c "'$1'" </dev/null 2>&1 | tr -d '\r'; }
sleep 30
R 'input keyevent 82; wm dismiss-keyguard'
echo "== warm profile"; for i in 1 2 3 4 5; do R 'am force-stop com.android.settings; am start -W -n com.android.settings/.Settings | grep TotalTime; sleep 3'; done
R 'pm art dump com.android.settings; sleep 45'
for round in 1 2 3; do for f in verify speed-profile speed; do
echo "== compile $f round $round"
R "date +%s%N; cmd package compile -m $f -f com.android.settings; date +%s%N; pm art dump com.android.settings | grep -E \"status|location\"; logcat -d -s dex2oat64:I | grep took | tail -1; sleep 3"
for i in 1 2 3 4 5 6; do R 'am force-stop com.android.settings; sleep 1; am start -W -n com.android.settings/.Settings | grep -E "TotalTime"'; done
done; done
R 'cmd package compile --reset com.android.settings'
R 'find /data/dalvik-cache -name "*Settings*" | xargs ls -la'
echo "== sizes"
R 'cd /data/local/tmp; mkdir s; for f in verify speed-profile speed; do s=$(date +%s%N); dex2oat64 --dex-file=/system_ext/priv-app/Settings/Settings.apk --oat-file=/data/local/tmp/s/$f.odex --instruction-set=x86_64 --compiler-filter=$f $( [ $f != speed-profile ] || echo --profile-file=$(ls /data/misc/profiles/ref/com.android.settings/primary.prof /data/misc/profiles/cur/0/com.android.settings/primary.prof | head -1)) --runtime-arg -Xms64m --runtime-arg -Xmx512m; e=$(date +%s%N); echo $f $(((e - s) / 1000000)) ms; done; ls -la s; rm -r s; unzip -v /system_ext/priv-app/Settings/Settings.apk | grep dex; ls -la /system_ext/priv-app/Settings/Settings.apk /data/misc/profiles/*/*/com.android.settings/ /data/misc/profiles/ref/com.android.settings'
. $S/w/build/d2/mem.sh
echo "== watchdog"
R 'settings put global watchdog_timeout_millis 15000; logcat -c; date; getprop sys.system_server.start_count'
( R 'am hang --allow-restart' > $O/hang.txt & )
for i in $(seq 1 60); do sleep 5; n=$(R 'getprop sys.system_server.start_count'); [ "$n" = 2 ] && break; done
R 'date; getprop sys.system_server.start_count; sleep 40; getprop | grep sys.system_server; ls -la /data/anr; dumpsys dropbox | grep -i watchdog; cat /data/system/watchdog-timeout-history.txt'
R 'dumpsys dropbox --print system_server_watchdog | head -60'
R 'logcat -d -b all' > $O/watchdog2-logcat.txt
$C stop
