#!/bin/bash
# adb1.sh - record what adb prints for devices, features, shell exit codes, terminal modes and version
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; export AA_WORK=$S/w; P=$REPO; C=$P/examples/cuttlefish/cvd.sh
a() { echo "\$ adb $*"; timeout 30 $C adb "$@" </dev/null; echo "[status $?]"; }
a devices -l; a get-state; a get-serialno; a get-devpath; a features; a host-features; a track-devices --help | head -3
a shell 'exit 3'; a shell -x 'exit 3'; a shell 'echo out; echo err >&2' 2>/dev/null; a shell -x 'echo out; echo err >&2' 2>/dev/null
a exec-out screencap -p | head -c 8 | xxd; a shell screencap -p | head -c 30 | xxd
a shell -T tty; a shell -t tty; a shell -tt tty
a shell 'id; pwd; echo $PATH; echo $0 $-; getprop ro.adb.secure; getprop service.adb.tcp.port; getprop | grep -i adb'
a jdwp | head -5; a mdns check; a mdns services; a server-status; a reverse --list; a forward --list
a version; a help | tail -40
