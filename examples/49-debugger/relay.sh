#!/bin/bash
# relay.sh - make a port of the container of the virtual device visible on this machine.
#
# Usage: relay.sh PORT
#
# "cvd.sh adb forward" opens the port in the container, where adb runs. A debugger of this machine
# cannot see it. With a real device and AA_ADB=adb, this program is not necessary.
cd "$(dirname "$0")" && . ../env.sh
if [ "$1" = --one ]; then       # one connection, started by socat: standard input and output
    exec docker exec -i "$AA_CVD" bash -c "exec 3<>/dev/tcp/127.0.0.1/$2; cat <&3 & cat >&3; kill %1"
fi
exec socat "TCP-LISTEN:${1:?usage: relay.sh PORT},bind=127.0.0.1,reuseaddr,fork" "EXEC:./relay.sh --one $1"
