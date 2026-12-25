#!/bin/bash
# test.sh - check the map of the services, then talk to logd without its library.
cd "$(dirname "$0")" && . ../lib.sh
need_device
out=$(./daemons.sh)
echo "$out" | head -20
expect "logd has its three sockets" "^logd +[0-9]+ +logd +logd +[a-z]+ +logd,logdr,logdw" "$out"
expect "the zygote comes from the file of ro.zygote" "^zygote .*/init\.zygote[0-9_]+\.rc" "$out"
expect "services also come from the vendor and from APEXes" "/apex/.*\.rc" "$out"

push bin/logmini
word=mini$RANDOM
out=$(sh_user "$T/logmini write $word 'hello from a socket'; sleep 0.3; logcat -d -s $word")
echo "$out"
expect "logcat shows what we wrote to logdw" "I $word *: hello from a socket" "$out"
out=$(sh_user "log -t $word 'hello from liblog'; sleep 0.3; $T/logmini read 200 | grep $word; $T/logmini size")
echo "$out"
expect "logdr gives what liblog wrote" "^pid [0-9]+ uid 2000 I/$word: hello from liblog" "$out"
expect "the control socket gives the sizes" "^main +[0-9]+ bytes" "$out"
sh_user "rm $T/logmini"
finish
