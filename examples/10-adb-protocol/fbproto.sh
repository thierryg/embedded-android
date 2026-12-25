#!/bin/bash
# fbproto.sh - speak the fastboot protocol over TCP: the same as fbproto.py, in bash
#
# Usage: fbproto.sh HOST:PORT getvar NAME...
#        fbproto.sh HOST:PORT flash PARTITION FILE
#        fbproto.sh HOST:PORT command TEXT        for example: command reboot
set -uo pipefail
die() { echo "$*" >&2; exit 1; }

# [snippet:fastboot]
# be64 NUMBER: eight bytes, the highest first
be64() { printf "$(printf %016x "$1" | sed 's/../\\x&/g')"; }
# command TEXT [FILE]: send a command, then the file if the device asks for it
command_() {
    local size kind rest
    { be64 ${#1}; printf %s "$1"; } >&3
    while size=$((16#$(head -c 8 <&3 | od -An -tx1 | tr -d ' \n'))) && [ $size -ge 4 ]; do
        kind=$(head -c 4 <&3) rest=$(head -c $((size - 4)) <&3)
        case $kind in
        OKAY) echo "$rest"; return ;;
        DATA) { be64 "$(stat -Lc %s "$2")"; cat "$2"; } >&3 ;;
        INFO | TEXT) echo "(bootloader) $rest" >&2 ;;
        *) die "$1: FAILED ($rest)" ;;
        esac
    done
    die "the connection was closed"
}
# [/snippet]

[ $# -ge 3 ] || die "usage: fbproto.sh HOST:PORT getvar NAME... | flash PARTITION FILE | command TEXT"
exec 3<> "/dev/tcp/${1%:*}/${1##*:}" || die "no answer from $1"
printf FB01 >&3
[[ $(head -c 4 <&3) == FB* ]] || die "this is not fastboot"
case $2 in
getvar)
    for name in "${@:3}"; do
        value=$(command_ "getvar:$name") || exit 1
        echo "$name: $value"
    done ;;
command) command_ "$3" ;;
flash)
    size=$(stat -Lc %s "$4")
    command_ "download:$(printf %08x "$size")" "$4" > /dev/null || exit 1
    command_ "flash:$3" > /dev/null || exit 1
    echo "$3: $size bytes written" ;;
esac
