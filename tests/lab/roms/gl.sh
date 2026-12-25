#!/bin/bash
# gl.sh - last commit of REPO REF on android.googlesource.com, from lines "repo ref"
one() { j=$(curl -sS -m 40 "https://android.googlesource.com/$1/+log/$2?format=JSON&n=1" | tail -n +2 | python3 -I -c 'import json,sys
try:
  c=json.load(sys.stdin)["log"][0]; print(c["committer"]["time"],"|",c["message"].split("\n")[0][:70])
except Exception as e: print("ERR",e)'); echo "$1 $2 => $j"; }
export -f one
xargs -P 6 -L1 bash -c 'one "$1" "$2"' _
