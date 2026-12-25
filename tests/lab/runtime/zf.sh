#!/system/bin/sh
# zf.sh - send raw commands to the zygote socket to ask its PID and fork an application
Z=/dev/socket/zygote
printf '1\n--get-pid\n' | su system timeout 2 nc -U $Z | xxd
printf '8\n--runtime-args\n--setuid=99017\n--setgid=99017\n--runtime-flags=0\n--target-sdk-version=36\n--nice-name=org.example.fork\n--seinfo=default:targetSdkVersion=36\nandroid.app.ActivityThread\n' > /data/local/tmp/zf.txt
su system timeout 3 nc -U $Z < /data/local/tmp/zf.txt | xxd
rm /data/local/tmp/zf.txt
sleep 1
logcat -d | grep -E "org.example.fork|No pending app|Forked child" | tail -8
