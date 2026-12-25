#!/system/bin/sh
# network.sh - play the mobile network: send a message or a call to the virtual device.
#
#   network.sh sms NUMBER TEXT     deliver a short message
#   network.sh call NUMBER         ring
#   network.sh hangup NUMBER       the caller hangs up
#
# The simulator accepts these commands (AT+REMOTE...) on the same port as the usual ones.
# Runs as root on the device, next to atcmd. NUMBER is in the international format: +16505550142.
set -U                                      # characters are UTF-8, not bytes
here=${0%/*}
number=${2#+}

# Encode a message as the network does (SMS-DELIVER, 3GPP TS 23.040), with 16-bit characters.
# [snippet:pdu]
pdu() {
    digits=$number
    [ $((${#digits} % 2)) = 1 ] && digits=${digits}F
    swapped=
    while [ -n "$digits" ]; do              # two digits per byte, in reverse order
        rest=${digits#??}
        pair=${digits%"$rest"}
        swapped=$swapped${pair#?}${pair%?}
        digits=$rest
    done
    data=
    text=$1
    while [ -n "$text" ]; do
        rest=${text#?}
        char=${text%"$rest"}
        data=$data$(printf '%04X' $((1#$char)))     # mksh: 1#c is the code of the character c
        text=$rest
    done
    # no service center, type, reference, number, protocol, alphabet, length, text
    printf '00%s%02X91%s0008%02X%s' 0100 ${#number} "$swapped" $((${#data} / 2)) "$data"
}
# [/snippet]

case $1 in
sms)    "$here/atcmd" -n "AT+REMOTESMS=$(pdu "$3")" ;;
call)   "$here/atcmd" -n -w 1 "AT+REMOTECALL=4,0,0,\"$number\",145" ;;
hangup) "$here/atcmd" -n "AT+REMOTECALL=6,0,0,\"$number\",145" ;;
*)      echo "usage: network.sh sms NUMBER TEXT | call NUMBER | hangup NUMBER" >&2; exit 2 ;;
esac
