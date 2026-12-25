#!/bin/bash
# exp4.sh - the remaining experiments of author G on the second device, one start for all
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
for x in apex sepolicy vm locked verity; do
    s=$LAB/w/g44/tool/exp4-$x.sh
    [ -f "$s" ] && bash "$s" > "$LAB/w/g44/exp4-$x.log" 2>&1
done
exit 0
