#!/bin/bash
# test.sh - run a program of GNU/Linux on Android, with its own loader, and talk to it.
cd "$(dirname "$0")" && . ../lib.sh
need_device
[ "$(uname -m)" = "$(sh_user uname -m)" ] || { echo "54-meld: SKIP, another processor"; exit 0; }

# The two files that a dynamic program of glibc needs, from this machine.
loader=$(ldd bin/linux | grep -o '/[^ ]*ld-linux[^ ]*')
libc=$(ldd bin/linux | grep -o '/[^ ]*libc\.so\.6')
push bin/android; push bin/linux; push "$loader" ld-linux.so; push "$libc" libc.so.6

out=$(sh_user "$T/linux 1 2>&1")
echo "without its loader: $out"
expect "Android has no loader for glibc" "No such file" "$out"

out=$(sh_user "($T/ld-linux.so --library-path $T $T/linux 1 &) ; sleep 1; $T/android")
echo "$out"
expect "both C libraries on one kernel" "glibc 2\.[0-9]+ on Linux .*android" "$out"
pid=$(sed -n 's/.*process \([0-9]*\), user shell.*/\1/p' <<<"$out")
expect "the server knows its client" "my peer is process $pid of user 2000" "$out"
sh_user "cd $T && rm android linux ld-linux.so libc.so.6"
finish
