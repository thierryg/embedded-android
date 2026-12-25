#!/bin/bash
# 2nd-device-2-mem.sh - part of 2nd-device-2.sh; its memory test failed (push), see 2nd-device-3.sh
# mem.sh - part of session 2, sourced by s2.sh: zygote client, then memory pressure on the second device
echo "== zygote client"
( cd $P/examples/22-zygote-client && ZYGOTE_TEST=1 timeout 120 make check 2>&1 | tail -25 )
echo "== memory pressure"
$C adb push $P/examples/25-memhog/bin/memhog /data/local/tmp/ >/dev/null 2>&1
R 'chmod 755 /data/local/tmp/memhog; for a in com.android.settings/.Settings com.android.dialer/.main.impl.MainActivity com.android.contacts/.activities.PeopleActivity com.android.calendar/.AllInOneActivity com.android.messaging/.ui.conversationlist.ConversationListActivity com.android.gallery3d/.app.GalleryActivity com.android.deskclock/.DeskClock; do am start -n $a >/dev/null 2>&1; sleep 4; done; input keyevent HOME; sleep 15'
R 'dumpsys activity lru | cut -c1-110; free -m; grep -E "MemAvail|SwapFree" /proc/meminfo; ps -A -o NAME | grep -c "^com\|^android"; logcat -c'
R 'timeout 90 /data/local/tmp/memhog eat 4400 900 > /data/local/tmp/eat.txt; echo exit $?; tail -3 /data/local/tmp/eat.txt; sed -n "1~20p" /data/local/tmp/eat.txt; sleep 2; free -m; grep -E "MemAvail|SwapFree" /proc/meminfo; ps -A -o NAME | grep -c "^com\|^android"; dumpsys activity lru | cut -c1-110'
R 'logcat -d -b all | grep -E "lowmemorykiller|lmkd|killinfo|am_kill|am_proc_died|am_low_mem|am_mem_factor|onTrim|Killed process|oom-kill" | cut -c1-260 | head -80'
R 'dmesg | grep -iE "oom-kill|Killed process|invoked" | tail -5'
R 'dumpsys activity exit-info | grep -E "reason=3 " | head -5; rm /data/local/tmp/memhog /data/local/tmp/eat.txt'
