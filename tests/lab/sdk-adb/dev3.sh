#!/bin/bash
# dev3.sh - time adb commands: install modes, screen capture, logcat options, wireless settings and keygen
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
. $LAB/tmpI/env
D=$S/w/cvd; mkdir -p $D/I; A="docker exec -i -u $(id -u) -e HOME=$D -w $D/I android-cvd ../bin/adb -s 127.0.0.1:6520"
t() { echo "\$ $*"; local a=$(date +%s.%N); timeout ${T:-60} $A "$@" </dev/null 2>&1 | head -${N:-12}; echo "[$(echo "$(date +%s.%N) - $a" | bc | cut -c1-5) s]"; }
t version; t help | head -3
cp $P/examples/04-app/bin/*.apk $D/I/ 2>/dev/null; ls $D/I
for a in $D/I/*.apk; do f=$(basename $a); LD_LIBRARY_PATH=$S/w/tools/lib64 $S/w/tools/bin/aapt2 dump packagename $a; t install -r -t --no-streaming --no-incremental $f; t install -r -t --streaming --no-incremental $f;  t install -r -t --incremental $f; t install -r -t --fastdeploy $f; t install --abi arm64-v8a -r $f; break; done
t shell pm list packages -3; t shell cmd package list packages --apex-only --show-versioncode
t bugreport --help
t emu avd name
t disconnect 10.1.1.1:5555; t connect 127.0.0.1:1
T=3 t shell 'getevent -lp | head -20'
t shell screenrecord --time-limit 2 /data/local/tmp/I.mp4; t pull /data/local/tmp/I.mp4; t shell rm /data/local/tmp/I.mp4; file $D/I/I.mp4
t exec-out 'screenrecord --output-format=h264 --time-limit 1 - | wc -c'
t exec-out screencap -p; 
t shell dumpsys SurfaceFlinger --display-id
t shell wm size; t shell wm density; t shell cmd display get-displays | cut -c1-150
t shell settings get global adb_enabled; t shell getprop service.adb.tcp.port; t shell getprop persist.sys.usb.config
t shell cmd adb --help; t shell cmd adb is-wifi-supported; t shell cmd adb is-wifi-qr-supported
N=30 t shell cmd testharness help
t shell 'cat /data/misc/adb/adb_keys'; t shell ls -l /adb_keys
t logcat -g; t logcat -d -t 3; t logcat -d -v color -t 2; t logcat -d -b events -t 3 -v descriptive; t logcat -S | head -20
t logcat --pid=1 -d -t 2; t shell logcat -L -t 3; t shell logcat -p
t keygen k; ls -la $D/I/k*
