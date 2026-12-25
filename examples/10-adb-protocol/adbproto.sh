#!/bin/bash
# adbproto.sh - speak the protocols of adb without adb: the same as adbproto.py, in bash
#
# Usage: adbproto.sh version | devices | shell COMMAND | pull REMOTE LOCAL | push LOCAL REMOTE
#        adbproto.sh direct HOST:PORT SERVICE [KEY.pem]
# The connection is the file descriptor 3: bash opens TCP connections with /dev/tcp.
set -uo pipefail
tmp=$(mktemp -d) && trap 'rm -rf "$tmp"' EXIT
die() { echo "$*" >&2; exit 1; }

# dial HOST:PORT: open the connection
dial() { exec 3<> "/dev/tcp/${1%:*}/${1##*:}" || die "no answer from $1"; }

# [snippet:server]
# ask REQUEST: send four hexadecimal digits and the text; the server answers OKAY or FAIL
ask() {
    printf '%04x%s' ${#1} "$1" >&3
    [ "$(head -c 4 <&3)" = OKAY ] || die "error: $(answer)"
}
# answer: read a length and a text
answer() { local size; size=$(head -c 4 <&3) && head -c $((16#$size)) <&3; }
# service NAME: connect the descriptor 3 to a service of adbd
service() {
    dial "${ADB_SERVER:-127.0.0.1:5037}"
    if [ -n "${ANDROID_SERIAL:-}" ]; then ask "host:transport:$ANDROID_SERIAL"
    else ask host:transport-any; fi
    ask "$1"
}
# [/snippet]

# le32 NUMBER...: each number as four bytes, the lowest first
le32() {
    local n
    for n; do
        printf "\\x$(printf %02x $((n & 255)))\\x$(printf %02x $((n >> 8 & 255)))"
        printf "\\x$(printf %02x $((n >> 16 & 255)))\\x$(printf %02x $((n >> 24 & 255)))"
    done
}

# [snippet:shell]
# shell COMMAND: the output comes in packets: the stream, a length of four bytes, the data
shell() {
    local stream a b c d size
    service "shell,v2,raw:$*"
    printf '\x04\0\0\0\0' >&3                                     # close the standard input
    while read -r stream a b c d < <(head -c 5 <&3 | od -An -tu1); do
        size=$((a | b << 8 | c << 16 | d << 24))
        case $stream in
        1) head -c $size <&3 ;;
        2) head -c $size <&3 >&2 ;;
        3) return "$(head -c 1 <&3 | od -An -tu1)" ;;
        esac
    done
}
# [/snippet]

# reply: read the four letters and the number of a reply of sync, into $name and $value
reply() {
    head -c 8 <&3 > "$tmp/reply"
    name=$(head -c 4 "$tmp/reply") value=$(od -An -tu4 -j 4 "$tmp/reply" | tr -d ' ')
    [ "$name" != FAIL ] || die "error: $(head -c "$value" <&3)"
}
pull() {
    service sync:
    { printf RECV; le32 ${#1}; printf %s "$1"; } >&3
    reply
    : > "$2"
    while [ "$name" = DATA ]; do head -c "$value" <&3 >> "$2"; reply; done
}
push() {
    local path size at=0 part
    path=$2,$((16#$(stat -Lc %f "$1"))) size=$(stat -Lc %s "$1")
    service sync:
    { printf SEND; le32 ${#path}; printf %s "$path"; } >&3
    while [ $at -lt "$size" ]; do
        part=$((size - at < 65536 ? size - at : 65536))
        { printf DATA; le32 $part; tail -c +$((at + 1)) "$1" | head -c $part; } >&3
        at=$((at + part))
    done
    { printf DONE; le32 "$(stat -Lc %Y "$1")"; } >&3
    reply
}

# show WAY COMMAND ARG0 ARG1 FILE: print one message
show() {
    local text
    text=$(head -c 40 "$5" | LC_ALL=C tr -c ' -~' .)
    [ "$2" != AUTH ] || text=...
    printf '%s %s %x %x %5d %s\n' "$1" "$2" "$3" "$4" "$(stat -c %s "$5")" "$text" |
        sed 's/ *$//' >&2
}
# send COMMAND ARG0 ARG1 [FILE]: write a header of six words, and the data
send() {
    local file=${4:-/dev/null} number sum
    [ -n "${4:-}" ] || { : > "$tmp/none"; file=$tmp/none; }
    number=$(printf %s "$1" | od -An -tu4 | tr -d ' ')
    sum=$(od -An -v -tu1 "$file" | awk '{ for (i = 1; i <= NF; i++) s += $i } END { print s + 0 }')
    le32 "$number" "$2" "$3" "$(stat -c %s "$file")" "$sum" $((number ^ 0xffffffff)) >&3
    cat "$file" >&3
    show "->" "$1" "$2" "$3" "$file"
}
# receive: read a message into $command, $arg0, $arg1, and the file $tmp/data
receive() {
    local size
    head -c 24 <&3 > "$tmp/head"
    [ -s "$tmp/head" ] || die "the connection was closed"
    command=$(head -c 4 "$tmp/head")
    read -r _ arg0 arg1 size _ < <(od -An -w24 -tu4 "$tmp/head")
    head -c "$size" <&3 > "$tmp/data"
    show "<-" "$command" "$arg0" "$arg1" "$tmp/data"
}
direct() {
    dial "$1"
    printf 'host::features=shell_v2,cmd' > "$tmp/out"
    send CNXN 0x01000001 $((1 << 20)) "$tmp/out"
    receive
    if [ "$command" = AUTH ] && [ -n "${3:-}" ]; then
        openssl pkeyutl -sign -inkey "$3" -pkeyopt digest:sha1 < "$tmp/data" > "$tmp/out"
        send AUTH 2 0 "$tmp/out"
        receive
    fi
    [ "$command" = CNXN ] || die "adbd refuses: $command"
    printf '%s\0' "$2" > "$tmp/out"
    send OPEN 1 0 "$tmp/out"
    while receive; [ "$command" != CLSE ]; do
        [ "$command" != WRTE ] || { cat "$tmp/data"; send OKAY 1 "$arg0"; }
    done
}

case ${1:-}:$# in
version:1) dial "${ADB_SERVER:-127.0.0.1:5037}"; ask host:version; echo $((16#$(answer))) ;;
devices:1) dial "${ADB_SERVER:-127.0.0.1:5037}"; ask host:devices; answer ;;
shell:[2-9] | shell:??) shift; shell "$@" ;;
pull:3)    pull "$2" "$3" ;;
push:3)    push "$2" "$3" ;;
direct:[34]) shift; direct "$@" ;;
*)          die "usage: adbproto.sh version | devices | shell COMMAND | pull REMOTE LOCAL |" \
                "push LOCAL REMOTE | direct HOST:PORT SERVICE [KEY.pem]" ;;
esac
