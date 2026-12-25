#!/bin/bash
# 22-pss-growth.sh - device, root: PSS of the children of the zygote before and after three applications
m() { for p in "$@"; do pid=$(pidof $p); echo "$p pid=$pid $(grep -E "^(Rss|Pss|Private_Dirty):" /proc/$pid/smaps_rollup | tr -s " " | cut -d" " -f1,2 | tr "\n" " ")"; done; }
t() { s=0; n=0; for p in $(ps -A -o PID,PPID | awk -v z=$(pidof zygote64) "\$2==z{print \$1}"); do v=$(grep "^Pss:" /proc/$p/smaps_rollup 2>/dev/null | tr -dc 0-9); s=$((s + ${v:-0})); n=$((n + 1)); done; echo "$n children, sum of the PSS $s kB"; }
A="com.android.contacts com.android.deskclock com.android.messaging"
for a in $A; do am force-stop $a; done; sleep 3; t
for a in com.android.contacts/.activities.PeopleActivity com.android.deskclock/.DeskClock com.android.messaging/.ui.conversationlist.ConversationListActivity; do am start -W -n $a >/dev/null; sleep 5; t; done
m $A; input keyevent HOME; for a in $A; do am force-stop $a; done
