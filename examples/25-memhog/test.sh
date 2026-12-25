#!/bin/bash
# test.sh - RSS, PSS and swap follow the operations; a cgroup limits the damage.
cd "$(dirname "$0")" && . ../lib.sh
need_device
push bin/memhog
push cage.sh
out=$(sh_root "$T/memhog lesson")
echo "$out"
# value LINE COLUMN: a number of the table (2: RSS, 3: PSS, 4: USS, 5: swap)
value() { grep "^$1 " <<<"$out" | sed "s/^$1 *//" | awk -v c="$2" '{ print $c }'; }
# between NAME LOW VALUE HIGH
between() { [ "$2" -le "$3" ] && [ "$3" -le "$4" ] && ok "$1: $3 kB" || ko "$1: $3 kB, not in $2-$4"; }
between "mmap alone costs nothing" 0 "$(value 'mmap 32 MB' 2)" 8000
between "written pages are in RSS" 32768 "$(value 'write in each page' 2)" 42000
between "shared pages count for one half in the PSS" 16000 "$(value 'child after fork' 3)" 21000
between "a write makes private pages" 16384 "$(value 'child writes one half' 4)" 21000
between "PAGEOUT moves them to the swap" 30000 "$(value 'MADV_PAGEOUT' 5)" 33000
out=$(sh_root "sh $T/cage.sh 64M max $T/memhog eat 96" | tail -5)
echo "$out"
expect "with swap, the program ends" "exit code 0" "$out"
out=$(sh_root "sh $T/cage.sh 64M 0 $T/memhog eat 96" | tail -5)
echo "$out"
expect "without swap, it is killed" "exit code 137" "$out"
expect "by the kernel, in its group" "oom_kill 1" "$out"
sh_user "rm $T/memhog $T/cage.sh"
finish
