#!/bin/bash
# test.sh - list the ports of the audio HAL, then play half a second through it.
cd "$(dirname "$0")" && . ../lib.sh
need_device
push bin/halplay
ports=$(sh_root "$T/halplay -l")
expect "the HAL has a loudspeaker" "device +Speaker +OUT_SPEAKER" "$ports"
expect "a route leads to it" "^route .* -> 1$" "$ports"
out=$(sh_root "$T/halplay -t 300")
echo "$out"
expect "a burst makes the stream active" "^burst +status 0, state ACTIVE" "$out"
expect "the drain empties the buffer" "^getStatus +status 0, state IDLE +[1-9][0-9]* frames" "$out"
expect "the stream returns to standby" "^standby +status 0, state STANDBY" "$out"
sh_user "rm $T/halplay"
finish
