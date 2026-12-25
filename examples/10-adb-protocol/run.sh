#!/bin/bash
# run.sh - run a program of this directory in the container of the virtual device
#
# Usage: run.sh PROGRAM ARGS...      for example: run.sh adbproto.py devices
# The adb server and the port of the device are only reachable there. The current directory is
# $AA_WORK/cvd/proto: files that the program reads or writes are there.
. "$(dirname "$0")/../env.sh"
[ "${CVD_NUM:-1}" = 1 ] || AA_CVD=$AA_CVD$CVD_NUM
program=$1 && shift
mkdir -p "$AA_WORK/cvd/proto"
text=$(cat "$(dirname "$0")/$program")
case $program in
*.py) set -- python3 -c "$text" "$@" ;;
*)    set -- bash -c "$text" "$program" "$@" ;;
esac
exec docker exec -i -u "$(id -u)" -w "$AA_WORK/cvd/proto" \
    -e ANDROID_SERIAL="${ANDROID_SERIAL-127.0.0.1:$((6519 + ${CVD_NUM:-1}))}" "$AA_CVD" "$@"
