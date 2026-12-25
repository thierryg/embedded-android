#!/bin/bash
# misc.sh - misc.py in bash: decode the partition "misc", the mailbox between Android and
# the bootloader.
#
# usage: misc.sh IMAGE       a copy of /dev/block/by-name/misc
[ $# = 1 ] || { sed -n '2,5s/^# \{0,1\}//p' "$0" >&2; exit 1; }
image=$1

# number OFFSET SIZE: a little-endian integer of the image
number() { od -An -v -t "u$2" -j "$1" -N "$2" "$image" | tr -d ' '; }

# text OFFSET SIZE: a C string stored in a fixed size field
text() {
    local value
    value=$(dd if="$image" bs=1 skip="$1" count="$2" status=none | tr '\0' '\1' | cut -d $'\1' -f 1 |
        tr '\n' ' ' | sed 's/^ *//; s/ *$//')
    echo "${value:-(empty)}"
}

echo "command   : $(text 0 32)"
echo "status    : $(text 32 32)"
echo "recovery  : $(text 64 768)"

# The A/B control block: priority, tries left, successful boot of each slot. "BCAB" is its magic.
if [ "$(number 2052 4)" = $((0x42414342)) ]; then
    crc=$(dd if="$image" bs=1 skip=2048 count=28 status=none | gzip -c | tail -c 8 | od -An -tu4 -N4 | tr -d ' ')
    [ "$crc" = "$(number 2076 4)" ] && good=good || good=BAD
    count=$(($(number 2057 1) & 7))
    echo "slots     : version $(number 2056 1), $count slots, active $(text 2048 4), CRC $good"
    for ((i = 0; i < count; i++)); do
        first=$(number $((2060 + 2 * i)) 1) second=$(number $((2061 + 2 * i)) 1)
        slot=abcd
        echo "  slot ${slot:i:1}  : priority $((first & 15)), tries left $((first >> 4 & 7))," \
             "successful $((first >> 7)), verity corrupted $((second & 1))"
    done
else
    echo "slots     : no control block"
fi

# The system space: a version byte, then a packed magic number, in blocks of 64 bytes.
merge=(none unknown snapshotted merging cancelled)
i=0
for entry in virtual_ab:0x56740AB0 memtag:0x5AFEFE5A kcmdline:0x6AB5110C misctrl:0x736D6F72 gsi:0x6D677369; do
    at=$((32768 + 64 * i)) name=${entry%:*}
    i=$((i + 1))
    if [ "$(number $((at + 1)) 4)" != $((${entry#*:})) ]; then
        printf '%-10s: not written\n' "$name"
    elif [ "$name" = virtual_ab ]; then
        printf '%-10s: version %d, merge status %s, source slot %d\n' "$name" "$(number $at 1)" \
            "${merge[$(number $((at + 5)) 1)]}" "$(number $((at + 6)) 1)"
    else
        printf '%-10s: version %d, value 0x%02x\n' "$name" "$(number $at 1)" "$(number $((at + 5)) 1)"
    fi
done
