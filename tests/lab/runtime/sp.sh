#!/bin/bash
# sp.sh - observe which zygote starts each process of a test application, including zygote_next
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $REPO/examples/22-zygote-species; . ../lib.sh
install_apk bin/species.apk
sh_user "am instrument -w org.example.species/.Report" > $LAB/tmpd/sp.out &
sleep 4
sh_root 'ps -A -o USER,PID,PPID,RSS,LABEL,NAME | grep -E "zygote|species|^USER"; getprop init.svc.zygote_next'
wait; cat $LAB/tmpd/sp.out
sh_root 'logcat -d | grep -E "zygote_next|species" | grep -vE "BackupM|AppsFil|LauncherA|Shortcut" | tail -40'
