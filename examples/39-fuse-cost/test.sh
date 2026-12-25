#!/bin/bash
# test.sh - compare the shared storage with the file system below.
. ../lib.sh
need_device
A=/sdcard/Android/data/com.android.shell/files
[ -n "$(sh_user "ls -d /sdcard/Android/data/com.android.shell 2>/dev/null")" ] || made=1
trap 'sh_user "rm -f $T/fusecost"
    [ -n "$made" ] && sh_user "rmdir $A /sdcard/Android/data/com.android.shell"' EXIT
push bin/fusecost
sh_user "mkdir -p $A"
out=$(sh_user "$T/fusecost -s 32 -n 200 /sdcard/Download $A $T 2>&1")
echo "$out"
# The value of a column (1: write ... 7: delete) for a directory, without the decimals.
value() { awk -v dir="$2" -v col="$1" '$NF == dir { printf "%d", $col }' <<<"$out"; }
# Success if the first number is at least N times the second one.
times() { [ "$(($2 + 0))" -ge "$(($3 * $1))" ] && echo yes || echo "no: $2 and $3"; }
expect "three lines" '^3$' "$(grep -c /files\$\\\|/tmp\$\\\|/Download\$ <<<"$out")"
expect "MediaProvider makes creation slow (x20)" '^yes' \
    "$(times 20 "$(value 3 /sdcard/Download)" "$(value 3 $T)")"
expect "the directory of an application is faster (x10)" '^yes' \
    "$(times 10 "$(value 3 /sdcard/Download)" "$(value 3 $A)")"
expect "reads are fast (> 100 MB/s)" '^yes' \
    "$(times 1 "$(value 2 /sdcard/Download)" 100)"
expect "nothing remains" '^0$' "$(sh_user "ls -a /sdcard/Download $A | grep -c fusecost")"
expect "error for a missing directory" 'No such file' "$(sh_user "$T/fusecost /sdcard/none 2>&1")"
finish
