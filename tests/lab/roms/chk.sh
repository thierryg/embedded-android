#!/bin/bash
# chk.sh - print the final HTTP status of each URL read on stdin
chk1() { r=$(curl -sS -L -m 25 -A 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/140 Safari/537.36' -o /dev/null -w '%{http_code} %{url_effective}' "$1" 2>&1 | tail -1); echo "$1 => $r"; }
export -f chk1
xargs -P 10 -I{} bash -c 'chk1 "$1"' _ {} | sort
