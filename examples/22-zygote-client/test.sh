#!/bin/bash
# test.sh - compare the messages of the two programs, then ask a zygote for its number, its
# ABIs and a new process. The second part runs only with ZYGOTE_TEST=1, because it takes the
# place of system_server for a moment: use a device that nobody else uses, for example
#   CVD_NUM=2 ZYGOTE_TEST=1 make check
cd "$(dirname "$0")" && . ../lib.sh
fork=(fork -n org.example.fork android.app.ActivityThread)
a=$(python3 zygotectl.py -x "${fork[@]}") b=$(./zygotectl.sh -x "${fork[@]}")
expect "the message starts with the number of lines that follow" "^$(($(wc -l <<<"$a") - 1))$" \
    "$(head -1 <<<"$a")"
[ "$a" = "$b" ] && ok "Python and bash build the same message" || ko "messages: $a / $b"
if [ "${ZYGOTE_TEST:-}" != 1 ]; then
    echo "the requests to the zygote are not tested: set ZYGOTE_TEST=1 on a device of your own"
    finish
    exit
fi
need_device
export ADB="${AA_ADB:-../cuttlefish/cvd.sh adb}"
zygote=$(sh_root 'getprop init.svc_debug_pid.zygote')
for tool in "python3 zygotectl.py" ./zygotectl.sh; do
    expect "$tool pid" "^pid $zygote$" "$($tool pid)"
    expect "$tool abi" "^abi $(sh_user getprop ro.product.cpu.abilist64)$" "$($tool abi)"
    out=$($tool "${fork[@]}")
    expect "$tool fork" "^pid [0-9]+ wrapper 0$" "$out"
    pid=$(awk '{print $2}' <<<"$out")
    sleep 1
    expect "the activity manager does not know process $pid" "No pending application record" \
        "$(sh_root "logcat -d -s ActivityManager:W" | grep "pid $pid ")"
    expect "process $pid is gone" "^$" "$(sh_user "ps -o PID= -p $pid")"
done
sh_user 'am force-stop com.android.settings'
expect "system_server still starts processes" "Status: ok" \
    "$(sh_user 'timeout 20 am start -W -n com.android.settings/.Settings')"
finish
