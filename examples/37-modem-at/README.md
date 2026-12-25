# 37-modem-at: speak AT to the modem, and play the network

`atcmd.c` is a small terminal for the AT commands of a modem: a serial port (`-d /dev/ttyUSB2`), or
the modem simulator of Cuttlefish, which the vendor service of the virtual device also uses.
`network.sh` uses it to send a short message or a call to the device, as an operator would.

    make check
    cvd=../cuttlefish/cvd.sh
    $cvd sh "/data/local/tmp/atcmd AT+CSQ 'AT+COPS?' 'AT+CGDCONT?'"
    $cvd sh "/data/local/tmp/network.sh sms +16505550142 'Bonjour'"
    $cvd adb logcat -b radio

Expected result: the modem answers, the message arrives in the provider `content://sms`, and the
state of the telephone goes to RINGING, then to IDLE. The test removes the message and the call
from the history.
