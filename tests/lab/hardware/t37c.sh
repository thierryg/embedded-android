#!/bin/bash
# t37c.sh - disable then enable mobile data, record the radio log, and check connectivity
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/37-modem-at; . ../lib.sh
grep RILJ $AA_WORK/../tmpF/radio.txt | cut -c1-200 | tail -20
sh_root "content delete --uri content://sms --where \"address='+16505550142'\"; content query --uri content://sms --projection address:body; content query --uri content://mms-sms/conversations?simple=true --projection _id:message_count"
T0=$(sh_user "date '+%m-%d %H:%M:%S.000'" | tr -d '\r')
sh_user "cmd phone data disable"; sleep 2; sh_user "cmd phone data enable"; sleep 5
sh_user "logcat -b radio -d -T '$T0'" > $AA_WORK/../tmpF/radiodata.txt
sh_user "dumpsys connectivity | grep 'Active default'; ping -c 1 -W 2 8.8.8.8 | grep received"
