#!/bin/bash
# test.sh - copy the program to the device, run it, and check what it says.
cd "$(dirname "$0")" && . ../lib.sh
need_device
file=$(file -b bin/hello)
expect "the loader is the one of Android" "/system/bin/linker64" "$file"
push bin/hello
out=$(sh_user $T/hello)
echo "$out"
expect "it runs as the user shell" "user 2000" "$out"
expect "it reads the properties" "ro.build.version.release +[0-9]+" "$out"
finish
