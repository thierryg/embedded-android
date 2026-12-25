#!/bin/bash
# zipget.sh - list or extract some files of a zip archive that stays on its server.
#
# Usage: zipget.sh URL                      list: size, compressed size, name
#        zipget.sh URL DIRECTORY REGEX...   extract the files whose name matches one expression
#
# Same output as zipget.py. The table of contents of a zip file is at its end. The program reads
# it with od and awk, then fetches the bytes of each file and lets gzip decompress them and
# verify the CRC.
set -euo pipefail
export LC_ALL=C
[ $# = 1 ] || [ $# -ge 3 ] && [ "$1" != -h ] || { sed -n '2,8s/^# \{0,1\}//p' "$0"; exit 1; }
url=$1
work=$(mktemp -d)
trap 'rm -r "$work"' EXIT

# Write the bytes $1 to $2 of the archive to the standard output.
range() { curl -fsS -r "$1-$2" "$url"; }
# Print the little endian number of $3 bytes at the offset $2 of the file $1.
number() { od -An -v -tu"$3" -j "$2" -N "$3" "$1" | tr -d ' '; }
# Print the four bytes of the number $1, in the order of a gzip file.
bytes() { printf "\\x$(printf %02x $(($1 & 255)))\\x$(printf %02x $(($1 >> 8 & 255)))"
          printf "\\x$(printf %02x $(($1 >> 16 & 255)))\\x$(printf %02x $(($1 >> 24 & 255)))"; }

# The end record gives the place of the table; a file above 4 GB has a second record, of 64 bits.
size=$(curl -fsSI "$url" | tr -d '\r' |
    awk -F': ' 'tolower($1) == "content-length" { print $2 }')
range $((size > 66000 ? size - 66000 : 0)) $((size - 1)) >"$work/end"
at=$(grep -obUaP 'PK\x05\x06' "$work/end" | tail -1 | cut -d: -f1)
length=$(number "$work/end" $((at + 12)) 4) start=$(number "$work/end" $((at + 16)) 4)
if [ "$start" = 4294967295 ]; then
    at=$(grep -obUaP 'PK\x06\x06' "$work/end" | tail -1 | cut -d: -f1)
    length=$(number "$work/end" $((at + 40)) 8) start=$(number "$work/end" $((at + 48)) 8)
fi
range "$start" $((start + length - 1)) >"$work/table"

# One line per file: size, compressed size, offset, CRC, method, mode, name.
od -An -v -tu1 -w1 "$work/table" | awk '
    BEGIN { for (i = 32; i < 127; i++) char[i] = sprintf("%c", i) }
    # Return the little endian number of n bytes at the offset p.
    function le(p, n,    value) { while (n--) value = value * 256 + b[p + n]; return value }
    { b[NR - 1] = $1 + 0 }
    END {
        for (p = 0; p + 46 <= NR; p += 46 + n + extra + comment) {
            n = le(p + 28, 2); extra = le(p + 30, 2); comment = le(p + 32, 2); name = ""
            for (i = 0; i < n; i++) name = name char[b[p + 46 + i]]
            full = le(p + 24, 4); packed = le(p + 20, 4); offset = le(p + 42, 4)
            for (e = p + 46 + n; e < p + 46 + n + extra; e += 4 + le(e + 2, 2))
                if (le(e, 2) == 1) {                      # the numbers that need 64 bits
                    q = e + 4
                    if (full == 4294967295) { full = le(q, 8); q += 8 }
                    if (packed == 4294967295) { packed = le(q, 8); q += 8 }
                    if (offset == 4294967295) offset = le(q, 8)
                }
            if (name !~ /\/$/) printf "%.0f %.0f %.0f %.0f %d %d %s\n", full, packed, offset,
                le(p + 16, 4), le(p + 10, 2), int(le(p + 38, 4) / 65536), name
        }
    }' >"$work/list"

if [ $# = 1 ]; then cut -d' ' -f1,2,7- "$work/list"; exit; fi
directory=$2; shift 2
regex=$(printf '%s|' "$@")
while read -r full packed offset crc method mode name; do
    grep -qP -- "${regex%|}" <<<"$name" || continue
    case /$name/ in //* | */../*) echo "zipget: dangerous name $name" >&2; exit 1 ;; esac
    mkdir -p "$directory/$(dirname "$name")"
    # The local header repeats the name, and its extra field has its own length.
    range "$offset" $((offset + 30 + ${#name} + 1000 + packed)) >"$work/file"
    skip=$((30 + $(number "$work/file" 26 2) + $(number "$work/file" 28 2)))
    if [ "$method" = 0 ]; then
        tail -c +$((skip + 1)) "$work/file" | head -c "$packed" >"$directory/$name" || true
    else
        { printf '\x1f\x8b\x08\0\0\0\0\0\0\3'
          { tail -c +$((skip + 1)) "$work/file" || true; } | head -c "$packed"
          bytes "$crc"; bytes "$full"; } | gzip -dc >"$directory/$name"
    fi
    [ $((mode & 0111)) = 0 ] || chmod 755 "$directory/$name"
    echo "$name"
done <"$work/list"
