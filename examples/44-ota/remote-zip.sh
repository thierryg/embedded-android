#!/bin/bash
# remote-zip.sh - extract some members of a ZIP archive that stays on its server.
#
# Usage: remote-zip.sh list URL [REGEX]             size and name of the members
#        remote-zip.sh get URL DIRECTORY REGEX      extract the members whose name matches
#
# The table of a ZIP archive is at its end, and each member is compressed alone: with HTTP
# ranges, a few kilobytes are enough to know everything, and only the useful members travel.
# An updater does the same with a package of 1 GB: it reads payload_properties.txt, then gives
# the offset of payload.bin to update_engine, which streams it. Archives above 4 GB (zip64) are
# not supported.
set -euo pipefail
export LC_ALL=C
fail() { echo "remote-zip.sh: $*" >&2; exit 1; }
[ $# -ge 2 ] || { sed -n '4,5p' "$0" | sed 's/^# //' >&2; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# range FIRST LAST FILE: read a part of the archive
range() { curl -sSfL --retry 3 -r "$1-$2" -o "$3" "$url"; }
# hex FILE OFFSET SIZE: an integer, stored with the lowest byte first
number() { echo $((16#$(tail -c +$(($2 + 1)) "$1" | head -c "$3" | xxd -p -c1 | tac | tr -d '\n'))); }

# The first request also gives the size of the archive, and the final address after redirections.
url=$2
url=$(curl -sSfL -r 0-0 -D "$tmp/headers" -o /dev/null -w '%{url_effective}' "$url")
size=$(tr -d '\r' < "$tmp/headers" | awk -F/ 'tolower($0) ~ /^content-range:/ { n = $NF } END { print n }')
[ -n "$size" ] || fail "this server does not support ranges"

# [snippet:directory]
# table: the central directory, one line per member: offset, method, sizes, crc, length, name
table() {
    local start count length at
    start=$((size > 65557 ? size - 65557 : 0))
    range $start $((size - 1)) "$tmp/end"
    # the last occurrence of the signature PK 05 06
    at=$(od -An -v -tx1 -w1 "$tmp/end" | awk '
        { b = $1; if (p3 == "50" && p2 == "4b" && p1 == "05" && b == "06") at = NR - 4
          p3 = p2; p2 = p1; p1 = b } END { print at }')
    [ -n "$at" ] || fail "not a ZIP archive"
    count=$(number "$tmp/end" $((at + 10)) 2)
    length=$(number "$tmp/end" $((at + 12)) 4)
    start=$(number "$tmp/end" $((at + 16)) 4)
    range $start $((start + length - 1)) "$tmp/directory"
    od -An -v -tu1 -w1 "$tmp/directory" | awk -v count="$count" '
        function le(o, n,   v) { v = 0; while (n-- > 0) v = v * 256 + b[o + n]; return v }
        { b[NR - 1] = $1 }
        END {
            for (o = 0; count-- > 0; o += 46 + n + le(o + 30, 2) + le(o + 32, 2)) {
                n = le(o + 28, 2); name = ""
                for (i = 0; i < n; i++) name = name sprintf("%c", b[o + 46 + i])
                printf "%d %d %d %d %d %d %s\n", le(o + 42, 4), le(o + 10, 2), le(o + 20, 4),
                       le(o + 24, 4), le(o + 16, 4), n, name
            }
        }'
}
# [/snippet]

# le32 NUMBER: four bytes, the lowest first
le32() { printf "$(printf '\\x%02x\\x%02x\\x%02x\\x%02x' $(($1 & 255)) $(($1 >> 8 & 255)) $(($1 >> 16 & 255)) $(($1 >> 24 & 255)))"; }

# extract OFFSET METHOD COMPRESSED SIZE CRC NAME-LENGTH FILE
extract() {
    local data
    mkdir -p "$(dirname "$7")"
    [ "$4" -gt 0 ] || { : > "$7"; return; }
    range "$1" $(($1 + 30 + $6 + 4096 + $3 > size ? size - 1 : $1 + 30 + $6 + 4096 + $3)) "$tmp/member"
    data=$((30 + $(number "$tmp/member" 26 2) + $(number "$tmp/member" 28 2)))
    case $2 in
    0) tail -c +$((data + 1)) "$tmp/member" | head -c "$3" > "$7" || true ;;
    8)  # a "deflate" member is a gzip file without its header and its trailer: add them, and
        # gzip checks the CRC and the size
        { printf '\x1f\x8b\x08\0\0\0\0\0\0\x03'; tail -c +$((data + 1)) "$tmp/member" | head -c "$3" || true
          le32 "$5"; le32 "$4"; } | gzip -dc > "$7" || fail "$7 is damaged" ;;
    *) fail "$7: compression method $2" ;;
    esac
}

case $1 in
list) table | while read -r _ _ _ length _ _ name; do
          [[ $name =~ ${3:-.} ]] && printf '%12d %s\n' "$length" "$name"; done || true ;;
get)  [ $# = 4 ] || fail "get URL DIRECTORY REGEX"
      table > "$tmp/table"
      while read -r offset method packed length crc n name; do
          [[ $name =~ $4 && $name != */ ]] || continue
          case /$name/ in */../*) fail "suspicious name $name" ;; esac
          extract "$offset" "$method" "$packed" "$length" "$crc" "$n" "$3/$name"
          echo "$length $name"
      done < "$tmp/table" ;;
*) fail "unknown command $1" ;;
esac
