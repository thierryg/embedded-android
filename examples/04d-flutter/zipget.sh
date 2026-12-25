#!/bin/bash
# zipget.sh - list a zip file of a web server, or extract one member, without downloading it all.
#
# Usage: zipget.sh URL                    list (the output of unzip -v)
#        zipget.sh URL MEMBER FILE        extract MEMBER into FILE
#
# A zip file ends with a directory that gives the position of each member. The script asks the
# server for the end of the file only (HTTP range requests), and writes it at the right place of
# a sparse file, on which unzip works normally. An APK, an AAR and a JAR are zip files too.
set -euo pipefail
url=$1 member=${2:-} out=${3:-}
tail=${ZIP_TAIL:-1500000}                # enough for the directory of a few thousand members
d=$(mktemp -d)
trap 'rm -r "$d"' EXIT

size=$(curl -fsIL "$url" | tr -d '\r' | awk 'tolower($1) == "content-length:" { n = $2 } END { print n }')
[ "$tail" -gt "$size" ] && tail=$size
# range FIRST LAST: copy these bytes of the remote file to the same place of the sparse file
range() { curl -fsSL -r "$1-$2" "$url" | dd of="$d/zip" bs=1M seek="$1" oflag=seek_bytes conv=notrunc status=none; }
truncate -s "$size" "$d/zip"
range $((size - tail)) $((size - 1))
if [ -z "$member" ]; then
    echo "$url: $size bytes"
    unzip -v "$d/zip" | tail -n +2
    exit
fi
# zipinfo -v gives the offset and the compressed size; the local header is 30 bytes and a name
read -r offset length < <(zipinfo -v "$d/zip" "$member" 2>/dev/null | awk '
    /offset of local header from start/ { o = $NF }  /compressed size:/ && !c { c = $(NF - 1) }
    END { print o, c }')
end=$((offset + length + 30 + 1024))
[ $end -lt "$size" ] || end=$((size - 1))
range "$offset" $end
unzip -p "$d/zip" "$member" > "$out"
