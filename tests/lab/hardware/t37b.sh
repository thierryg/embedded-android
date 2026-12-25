#!/bin/bash
# t37b.sh - simulate an incoming SMS and call, check telephony state, then delete the records
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/37-modem-at; . ../lib.sh
push bin/atcmd; push network.sh
T0=$(sh_user "date '+%m-%d %H:%M:%S.000'" | tr -d '\r')
sh_root "$T/network.sh sms +16505550142 'Bonjour: 21 C'"; sleep 2
sh_user "content query --uri content://sms/inbox --projection address:body:date"
sh_root "$T/network.sh call +16505550142"; sleep 2
sh_user "dumpsys telephony.registry | grep -m3 -E 'mCallState|mCallIncoming'; dumpsys telecom | head -30"
sh_root "$T/network.sh hangup +16505550142"; sleep 1
sh_user "dumpsys telephony.registry | grep -m2 -E 'mCallState'"
sh_user "logcat -b radio -d -T '$T0' " > $AA_WORK/../tmpF/radio.txt
sh_user "content delete --uri content://sms --where \"address='+16505550142'\"; content query --uri content://sms/inbox --projection address:body; content delete --uri content://call_log/calls --where \"number='+16505550142'\"; content query --uri content://call_log/calls --projection number"
