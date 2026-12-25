#!/bin/bash
# t37.sh - send AT commands to the simulated modem and read the radio log
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/37-modem-at; . ../lib.sh
push bin/atcmd
sh_root "getprop ro.boot.modem_simulator_ports; $T/atcmd AT AT+CSQ 'AT+COPS?' 'AT+CEREG?' 'AT+CGDCONT?' 'AT+CPIN?' 'AT+CGACT?' AT+CLCC AT+FOO"
sh_root "logcat -b radio -d | tail -60 | cut -c1-220" | grep -vi imei
