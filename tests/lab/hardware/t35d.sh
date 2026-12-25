#!/bin/bash
# t35d.sh - watch camera metadata, mute the camera, and try unsupported capture sizes
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/35-camera-burst; . ../lib.sh
push bin/burst
sh_root 'ls /vendor/apex | grep -i camera; cmd media.camera watch start -m android.sensor.exposureTime,android.control.aeState'
sh_user "$T/burst -n 6" | tail -8
sh_root 'cmd media.camera watch dump | tail -25; cmd media.camera watch stop; cmd media.camera set-camera-mute 1'
sh_user "$T/burst -n 3" | tail -5
sh_root 'cmd media.camera set-camera-mute 0'
sh_user "$T/burst -n 3 -s 1856x1392" | tail -5
sh_user "$T/burst -n 3 -s 641x481" | tail -5
sh_user "rm $T/burst"
adb logcat -d | grep -E 'CameraService|Camera3' | tail -12 | cut -c1-180
sh_root 'dumpsys media.camera | sed -n "/events log/,/dynamic info/p" | head -12'
