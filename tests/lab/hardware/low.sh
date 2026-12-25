#!/system/bin/sh
# low.sh - force the low storage state, try an installation, and list the biggest writers from storaged
T=$(date '+%m-%d %H:%M:%S.000')
cmd devicestoragemonitor force-low; sleep 1
dumpsys devicestoragemonitor | head -6
pm install /data/local/tmp/ethconf.apk; pm uninstall org.example.ethconf
dumpsys notification | grep -iE "storage" | head -3 | cut -c1-200
cmd devicestoragemonitor reset; sleep 1; dumpsys devicestoragemonitor | head -4
rm /data/local/tmp/ethconf.apk
logcat -d -T "$T" | grep -iE "storage" | grep -v adbd | head -12 | cut -c1-200
grep -rn x /dev/null
dumpsys storaged | sed -n 1,3p
dumpsys storaged | awk 'NR>1 {w[$1]=$3+$7} END {for (u in w) print w[u], u}' | sort -rn | head -4
