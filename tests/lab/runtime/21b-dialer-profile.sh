#!/system/bin/sh
# 21b-dialer-profile.sh - device, root: record a real profile of the Dialer, compile with it, print sizes and time
p=com.android.dialer
pm compile --reset $p; pm art clear-app-profiles $p
for i in 1 2 3; do am force-stop $p; am start -W -n $p/.main.impl.MainActivity | grep TotalTime; sleep 10; kill -USR1 $(pidof $p); sleep 2; done
ls -la /data/misc/profiles/cur/0/$p/primary.prof
pm compile -m speed-profile -f $p; pm art dump $p | grep status; ls -la /data/misc/profiles/ref/$p/primary.prof
profman --dump-only --profile-file=/data/misc/profiles/ref/$p/primary.prof --apk=/product/priv-app/Dialer/Dialer.apk --dex-location=base.apk 2>&1 | cut -c1-140 | head -12
logcat -d -s dex2oat64:I | grep took | tail -1 | cut -c1-90; ls -la /data/dalvik-cache/x86_64/ | grep Dialer
