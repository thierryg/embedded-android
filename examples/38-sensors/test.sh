#!/bin/bash
# test.sh - list the sensors, then check the rates that the sensor service gives.
. ../lib.sh
need_device
trap 'sh_user "rm -f $T/sensors"' EXIT
push bin/sensors
S=$T/sensors
expect "list" ' 1 continuous +[0-9]+ .*[Aa]cceler' "$(sh_user $S)"
expect "gravity" ' -?9\.[0-9]{3}' "$(sh_user "$S -t 1 -n 3 -v")"
expect "50 events per second" '50 events.*period (19|20)\.[0-9] ms' "$(sh_user "$S -t 1 -r 50")"
expect "never faster than the sensor" 'period (9|10)\.[0-9] ms' "$(sh_user "$S -t 1 -r 1000 -n 100")"
expect "a shared sensor has one rate" '20 events.*period (9|10)\.[0-9] ms' \
    "$(sh_user "$S -t 4 -r 100 -n 300 >/dev/null & sleep 0.5; $S -t 4 -r 20 -n 20; wait")"
expect "alone, the same request gets its rate" 'period 50\.[0-9] ms' "$(sh_user "$S -t 4 -r 20 -n 20")"
expect "on-change: one event, then silence" 'Light.*: 1 events' "$(sh_user "$S -t 5 -n 2")"
expect "a sensor computed by the framework" 'Rotation Vector.*30 events' "$(sh_user "$S -t 11 -n 30")"
expect "unknown type" 'no sensor of type 999' "$(sh_user "$S -t 999 2>&1")"
finish
