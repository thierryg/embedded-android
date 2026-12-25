#!/bin/bash
# test.sh - check the answers that an application receives.
. ../lib.sh
need_device
trap 'sh_user "rm -f $T/scoped.sh"' EXIT
push scoped.sh
out=$(sh_root "$T/scoped.sh")
echo "$out"
line() { sed -n "$1p" <<<"$out"; } # the result of one access
expect "files of others are not listed" 'ok, no output' "$(line 1)"
expect "they cannot be read" 'Permission denied' "$(line 2)"
expect "a file of its own" 'ok, no output' "$(line 3)"
expect "listed" 'mine.txt$' "$(line 4)"
expect "read" 'mine$' "$(line 5)"
expect "no file at the root" 'not permitted' "$(line 6)"
expect "no text among the pictures" 'not permitted' "$(line 7)"
expect "the directory of another application is hidden" 'No such file' "$(line 8)"
expect "unknown package" 'no package' "$(sh_root "$T/scoped.sh org.none 2>&1")"
expect "nothing remains" '^0$' "$(sh_user "ls /sdcard/Download /sdcard/Android/data |
    grep -cE 'mine|report|org.example.other'")"
finish
