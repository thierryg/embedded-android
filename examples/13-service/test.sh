#!/bin/bash
# test.sh - install opald on a second virtual device, restart it, and check what init does.
# The second device keeps the first one intact: installing a service needs a writable
# /system ("adb remount") and two restarts.
cd "$(dirname "$0")" && . ../lib.sh
[ -z "${AA_ADB:-}" ] || { echo "13-service: SKIP, only on Cuttlefish"; exit 0; }
need_device
export CVD_NUM=2 CVD_MEM=${CVD_MEM:-3072} CVD_CPUS=${CVD_CPUS:-3}
CVD=../cuttlefish/cvd.sh
exec 9>"$AA_WORK/cvd2.lock"
flock 9 # one user of the second device at a time

# booted: wait until Android has started again
booted() {
    until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do
        "$CVD" adb connect 127.0.0.1:6521 >/dev/null 2>&1
        sleep 1
    done
}
# ask WORD: send one request to the socket of the daemon and print the answer
ask() { sh_root "echo $1 | nc -U /dev/socket/opald"; }

"$CVD" start || exit 1
trap '"$CVD" stop >/dev/null' EXIT
adb root >/dev/null; sleep 2; "$CVD" adb connect 127.0.0.1:6521 >/dev/null
out=$(adb remount -R 2>&1) # disables dm-verity, creates the overlays, restarts
echo "$out" | tail -2
sleep 5; booted
adb root >/dev/null; sleep 2; "$CVD" adb connect 127.0.0.1:6521 >/dev/null
adb remount 2>&1 | tail -1
push bin/opald; push opald.rc
sh_root "cp $T/opald /system/bin/opald; cp $T/opald.rc /system/etc/init/opald.rc
         chmod 755 /system/bin/opald; chmod 644 /system/etc/init/opald.rc
         chown root:shell /system/bin/opald; restorecon /system/bin/opald /system/etc/init/opald.rc"
# init may not create a socket that has only the default label of /dev/socket: opald needs a line
# in file_contexts. It borrows a type that exists; a product declares its own.
sh_root "echo; echo /dev/socket/opald u:object_r:uncrypt_socket:s0" >"$AA_WORK/opald_contexts"
push "$AA_WORK/opald_contexts" opald_contexts
sh_root "grep -q socket/opald /system/etc/selinux/plat_file_contexts ||
         cat $T/opald_contexts >> /system/etc/selinux/plat_file_contexts"
adb reboot; sleep 5; booted

expect "init has started the service" "running" "$(sh_root getprop init.svc.opald)"
expect "the socket has the owner and mode of the .rc file" "srw-rw---- 1 system system .*opald" \
    "$(sh_root ls -lZ /dev/socket/opald)"
expect "and the label of file_contexts" "uncrypt_socket" "$(sh_root ls -lZ /dev/socket/opald)"
first=$(ask status); echo "$first"
expect "the daemon runs as the user system" "uid 1000" "$first"
expect "the oom_score_adj of the .rc file is applied" "^-800$" "$(sh_root "cat /proc/\$(pidof opald)/oom_score_adj")"
expect "on boot && property" "^1$" "$(sh_root getprop debug.opald.boot)"
sh_root "setprop debug.opald.ping 1"; sleep 1
expect "on property" "^17" "$(sh_root getprop debug.opald.pong)"
sleep 5; ask crash >/dev/null; sleep 1
second=$(ask status); echo "$second"
expect "a service that has run for more than 5 s restarts at once" "requests 1" "$second"
ask crash >/dev/null
expect "after a second crash, init waits" "restarting" "$(sh_root "sleep 0.5; getprop init.svc.opald")"
sleep 6
expect "then starts it again" "requests 1" "$(ask status)"
[ "${first%% uid*}" != "${second%% uid*}" ] && ok "with another pid" || ko "same pid"
expect "onrestart has been executed" "^1$" "$(sh_root getprop debug.opald.restarted)"
sh_root "dmesg | grep opald" | grep -v "Parsing" | cut -c1-130 | tail -8
finish
