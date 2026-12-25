#!/bin/bash
# test.sh - test the tool for class paths, then the service in a process of its own: nothing is
# installed. "make check-system" runs the same classes inside system_server.
cd "$(dirname "$0")" && . ../lib.sh

# classpath.py and classpath.sh against a file made here
printf '\x0a\x0e\x0a\x0a/a/one.jar\x10\x02' > bin/fragment.pb
expect "a fragment is decoded" "^SYSTEMSERVERCLASSPATH /a/one.jar$" "$(./classpath.py bin/fragment.pb)"
./classpath.py bin/fragment.pb 1 /b/two.jar > bin/new.py.pb
./classpath.sh bin/fragment.pb 1 /b/two.jar > bin/new.sh.pb
cmp bin/new.py.pb bin/new.sh.pb && ok "the two versions write the same file" || ko "different files"
expect "and print the same list" "^same$" \
    "$([ "$(./classpath.py bin/new.py.pb)" = "$(./classpath.sh bin/new.py.pb)" ] && echo same)"

need_device
main=org.example.opal.server.OpalMain
push bin/opal-service.jar
push bin/libopal_service_jni.so
start="cd $T; LD_LIBRARY_PATH=$T CLASSPATH=$T/opal-service.jar app_process /system/bin --nice-name=opal_test $main"
sh_root "$start >/dev/null 2>&1 & sleep 1"
for _ in $(seq 20); do
    [ "$(sh_root service check opal)" = "Service opal: found" ] && break
    sleep 0.5
done
expect "the service answers" "^25$" "$(sh_root cmd opal get)"
out=$(sh_root "CLASSPATH=$T/opal-service.jar app_process /system/bin $main client 60")
echo "$out"
expect "a client changes the level" "level 60" "$out"
expect "and receives the event" "event: level 60" "$out"
expect "a bad level is refused" "level 101 is not in 0..100" "$(sh_root cmd opal set 101)"
expect "dumpsys shows the history" "25 -> 60 by uid 0" "$(sh_root dumpsys opal)"
expect "SELinux hides it from the shell: no entry in service_contexts" "opal: not found" \
    "$(sh_user service check opal)"
sh_root "pkill -f opal_test"
sh_root "cd $T && rm -f opal-service.jar libopal_service_jni.so"
sleep 1
expect "servicemanager forgets the dead service" "not found" "$(sh_root service check opal)"
finish
