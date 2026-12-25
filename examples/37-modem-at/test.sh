#!/bin/bash
# test.sh - ask the modem, then receive a message and a call that we send ourselves.
cd "$(dirname "$0")" && . ../lib.sh
need_device
if [ -z "$(sh_root getprop ro.boot.modem_simulator_ports)" ]; then
    echo "SKIP: this device has no modem simulator"; exit 0
fi
push bin/atcmd
push network.sh
caller=+16505550142                             # 555-01xx: numbers reserved for fiction
# wait for a state of the telephone (0 idle, 1 ringing, 2 in a call), then print the state
reach() { for _ in 1 2 3 4 5 6 7 8; do state | grep -q "=$1" && break; sleep 0.5; done; state; }
state() { sh_user "dumpsys telephony.registry | grep mCallState= | head -1" 2>/dev/null; }

out=$(sh_root "$T/atcmd 'AT+CPIN?' 'AT+COPS?' 'AT+CGDCONT?' && echo accepted")
echo "$out"
expect "the SIM is ready" "CPIN: READY" "$out"
expect "the commands are accepted" "accepted" "$out"
operator=$(sh_user getprop gsm.operator.numeric)
expect "the framework shows the operator of the modem" "COPS: .*$operator" "$out"
expect "an unknown command is refused" "CME ERROR.*refused" \
    "$(sh_root "$T/atcmd AT+FOO || echo refused" | tr '\n' ' ')"

sh_root "$T/network.sh sms $caller 'Température: 21 °C'"
sleep 2
expect "the message is received, accents included" "address=\\$caller, body=Température: 21 °C" \
    "$(sh_user "content query --uri content://sms/inbox --projection address:body")"

expect "no call" "mCallState=0" "$(state)"
sh_root "$T/network.sh call $caller"
expect "the telephone rings" "mCallState=1" "$(reach 1)"
sh_user input keyevent KEYCODE_CALL            # answer; otherwise a "missed call" stays on the screen
expect "we answered" "mCallState=2" "$(reach 2)"
expect "the modem has an active call" "CLCC: 1,1,0,.*${caller#+}" "$(sh_root "$T/atcmd AT+CLCC")"
sh_root "$T/network.sh hangup $caller"
expect "it stops" "mCallState=0" "$(reach 0)"

sh_root "content delete --uri content://sms --where \"address='$caller'\"
    content delete --uri content://call_log/calls --where \"number='$caller'\"
    rm $T/atcmd $T/network.sh"
finish
