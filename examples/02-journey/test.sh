#!/bin/bash
# test.sh - follow a touch and a connection in the running device, then survey its processes.
cd "$(dirname "$0")" && . ../lib.sh
need_device

# 1. A touch. The dump is made while the finger is still down, at the top edge of the screen.
push bin/tap
state=$(sh_user "($T/tap 500 1 1500 >/dev/null &); sleep 2.2; dumpsys input")
sleep 1.5
panel=$(grep -A1 'aa virtual touch screen$' <<<"$state" | grep -m1 Classes)
event=$(grep 'MotionEvent(.*action=DOWN.*(360.0, 1.3)' <<<"$state" | tail -1)
echo "$panel"
echo "$event" | cut -c1-150
expect "EventHub sees a multi-touch panel" "TOUCH_MT" "$panel"
expect "InputDispatcher received the event of the kernel" "source=TOUCHSCREEN, displayId=0" "$event"

# 2. A connection. The C library asks netd to mark the socket; raw system calls do not.
push bin/netpath
out=$(sh_user $T/netpath)
echo "$out"
expect "no mark after socket()" "after socket\(\) +mark 0x00000" "$out"
expect "netd has chosen a network at connect()" "after connect\(\) +mark 0x[0-9a-f]+: network [1-9]" "$out"
expect "a raw system call bypasses netd" "raw connect\(\) +mark 0x00000" "$out"

# 3. The survey.
push snapshot.sh
sh_root "sh $T/snapshot.sh" > bin/snapshot.txt
./owners.py bin/snapshot.txt | tee bin/owners.txt
expect "there are programs of the vendor" "^vendor +[0-9]+" "$(cat bin/owners.txt)"
expect "applications share the program of Zygote" " [0-9]{2,} /system/bin/app_process64" \
    "$(./owners.py -l bin/snapshot.txt)"
if diff <(./owners.sh bin/snapshot.txt) bin/owners.txt &&
   diff <(./owners.sh -l bin/snapshot.txt) <(./owners.py -l bin/snapshot.txt)
then ok "owners.sh prints the same thing"; else ko "owners.sh differs from owners.py"; fi

sh_user "rm $T/tap $T/netpath $T/snapshot.sh"
finish
