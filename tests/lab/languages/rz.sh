#!/bin/bash
# rz.sh URL [PATTERN]: list a remote zip by reading only its end (sparse local copy + unzip -v).
set -euo pipefail
u=$1; t=$(mktemp -d); trap 'rm -r "$t"' EXIT
size=$(curl -fsIL "$u" | tr -d '\r' | awk 'tolower($1)=="content-length:"{l=$2} END{print l}')
n=${N:-1500000}; [ $n -gt $size ] && n=$size
curl -fsSL -r $((size-n))-$((size-1)) -o $t/tail "$u"
truncate -s $((size-n)) $t/z; cat $t/tail >> $t/z
echo "$u $size bytes"; unzip -v $t/z 2>/dev/null | grep -E "${2:-.}" || true
