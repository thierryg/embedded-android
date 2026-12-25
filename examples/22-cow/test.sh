#!/bin/bash
# test.sh - read the memory of the children of the zygote and compare the two programs.
cd "$(dirname "$0")" && . ../lib.sh
need_device
push collect.sh
data=$(sh_root "sh $T/collect.sh")
sh_user "rm $T/collect.sh"
a=$(python3 cow.py -n 8 <<<"$data") b=$(./cow.sh -n 8 <<<"$data")
echo "$a"
[ "$a" = "$b" ] && ok "Python and bash print the same table" || ko "$(diff <(echo "$a") <(echo "$b"))"
expect "the zygote comes first" "zygote64" "$(sed -n 2p <<<"$a")"
expect "system_server is a child" "system_server" "$a"
read -r seen real < <(sed -n 's/.*: \([0-9]*\) MB seen.*, \([0-9]*\) MB.*/\1 \2/p' <<<"$a")
[ "$seen" -gt $((real * 5)) ] && ok "$real MB in memory serve as $seen MB" || ko "$seen $real"
finish
