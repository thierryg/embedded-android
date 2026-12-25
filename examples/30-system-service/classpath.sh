#!/bin/bash
# classpath.sh - read or extend a class path fragment of Android (/system/etc/classpaths/*.pb).
#
# Usage: classpath.sh FILE                    print the jars, one per line
#        classpath.sh FILE CLASSPATH PATH     print the fragment with one more jar, on stdout
#
# The same program as classpath.py, with xxd. See it for the format.
set -euo pipefail
names=(UNKNOWN BOOTCLASSPATH SYSTEMSERVERCLASSPATH DEX2OATBOOTCLASSPATH STANDALONE_SYSTEMSERVER_JARS)

# encode N: an integer as a varint, in hexadecimal
encode() {
    local n=$1
    while [ "$n" -gt 127 ]; do printf '%02x' $((n & 127 | 128)); n=$((n >> 7)); done
    printf '%02x' "$n"
}
# varint: decode the integer at $pos of $hex into $value, and move $pos after it
varint() {
    local byte shift=0
    value=0
    while :; do
        byte=$((16#${hex:pos*2:2})); pos=$((pos + 1))
        value=$((value | (byte & 127) << shift)); shift=$((shift + 7))
        [ $((byte & 128)) = 0 ] && return
    done
}
case $# in 1 | 3) ;; *) echo "usage: classpath.sh FILE [CLASSPATH PATH]" >&2; exit 1 ;; esac
if [ $# = 3 ]; then
    path=$(printf %s "$3" | xxd -p | tr -d '\n')
    body=0a$(encode ${#3})${path}10$(encode "$2")
    cat "$1"
    printf %s "0a$(encode $((${#body} / 2)))$body" | xxd -r -p
    exit
fi
hex=$(xxd -p "$1" | tr -d '\n') pos=0
while [ $((pos * 2)) -lt ${#hex} ]; do
    varint; varint; end=$((pos + value)) path='' classpath=0
    while [ $pos -lt $end ]; do
        varint; tag=$value; varint
        case $tag in
        10) path=$(xxd -r -p <<<"${hex:pos*2:value*2}"); pos=$((pos + value)) ;;
        16) classpath=$value ;;
        esac
    done
    echo "${names[$classpath]:-UNKNOWN} $path"
done
