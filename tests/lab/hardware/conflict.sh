#!/bin/bash
# conflict.sh - play through the audio HAL while another program uses audioserver, 8 times
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd "$REPO/examples/33-audio-hal" && . ../lib.sh
push bin/halplay; push ../33-aaudio-tone/bin/tone
for i in 1 2 3 4 5 6 7 8; do
    sh_user "$T/tone -m none -t 2" >/dev/null 2>&1 &
    sleep 0.$i; start=$SECONDS
    out=$(timeout 25 "$HERE/cuttlefish/cvd.sh" adb shell "su root $T/halplay -t 300" 2>&1); r=$?
    echo "run $i: exit status $r, $((SECONDS-start)) s: $(grep -vE '^"|^getStatus .*STANDBY' <<<"$out" | awk '{print $1":"$3$5}' | tr '\n' ' ')"
    wait
done
sh_user "rm -f $T/halplay $T/tone"
