#!/system/bin/sh
# solutions-2.sh - device, root: checks the answers on services and broadcasts of chapter 24
cd /data/local/tmp; p=org.example.states; ls /data/anr; pm install -r -t states.apk
echo "== 24.2"; cmd deviceidle tempwhitelist $p; am start-service -n "$p/.Life\$Work"; sleep 1; cat /proc/$(pidof $p)/oom_score_adj; dumpsys activity lru | grep states; 
echo "== provider test"; am force-stop $p; content call --uri content://$p --method hello
echo "== 24.3"; am force-stop $p; date +%H:%M:%S; am broadcast -f 0x10000000 --ei block 60000 -n "$p/.Life\$Beacon" >/dev/null & sleep 42; logcat -d -b events | grep am_anr | tail -1 | cut -c1-250; dumpsys activity exit-info $p | grep -A2 reason | head -3; am force-stop $p; pm uninstall $p; ls /data/anr
rm states.apk sol2.sh
