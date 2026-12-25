#!/bin/bash
# t37d.sh - test long SMS, concurrent AT access and a signal strength change on the simulated modem
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/37-modem-at; . ../lib.sh
push bin/atcmd; push network.sh
sh_user "cmd phone cc get-value -s 0 | wc -l; dumpsys activity service com.android.phone 2>&1 | head -5; dumpsys activity service TelephonyDebugService 2>&1 | head -5"
L=$(printf 'abcdefghij%.0s' 1 2 3 4 5 6 7 8 9 10)
sh_root "$T/network.sh sms +16505550142 $L"; sleep 2
sh_root "content query --uri content://sms/inbox --projection address:body; logcat -b radio -d -t 40 | grep -iE 'sms|RILJ' | tail -6 | cut -c1-160"
sh_root "($T/atcmd -w 5 AT > $T/f_out) & sleep 1; $T/network.sh sms +16505550142 hi; sleep 6; cat $T/f_out; rm $T/f_out; content query --uri content://sms/inbox --projection address:body"
sh_root "$T/atcmd -n AT+REMOTESIGNAL:20; sleep 1; $T/atcmd AT+CSQ; dumpsys telephony.registry | grep -oE 'mSignalStrength.*' | grep -oE 'CellSignalStrengthNr:.*' | head -1 | cut -c1-200; logcat -b radio -d -t 60 | grep -E 'SIGNAL|SSCtr' | tail -3 | cut -c1-200"
sh_root "content delete --uri content://sms --where \"address='+16505550142'\"; rm $T/atcmd $T/network.sh; cmd phone emergency-number-test-mode 2>&1 | head"
