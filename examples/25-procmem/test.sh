#!/bin/bash
# test.sh - both versions print the same tables, and the numbers are consistent.
cd "$(dirname "$0")" && . ../lib.sh
need_device
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT
push collect.sh
sh_root "sh $T/collect.sh" >"$tmp/memory"
sh_user "rm $T/collect.sh"
./procmem.py "$tmp/memory" >"$tmp/py"
./procmem.sh "$tmp/memory" >"$tmp/sh"
cat "$tmp/py"
cmp -s "$tmp/py" "$tmp/sh" && ok "same output in Python and in bash" || ko "the outputs differ"
expect "system_server is in the table" " -900 .* system_server$" "$(cat "$tmp/py")"
read -r _ _ rss pss uss _ <<<"$(grep '^total' "$tmp/py")"
awk "BEGIN { exit !($uss < $pss && $pss < $rss) }" && ok "USS < PSS < RSS: $uss, $pss, $rss MB" ||
    ko "USS < PSS < RSS: $uss, $pss, $rss MB"
finish
