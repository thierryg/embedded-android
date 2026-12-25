#!/bin/bash
# test.sh - check the virtual V4L2 camera of the kernel, with good and bad parameters.
. ../lib.sh
need_device
trap 'sh_root "rm -f $T/v4l2check.sh"' EXIT
push v4l2check.sh
before=$(sh_root "ls /dev/video*")
out=$(sh_root "$T/v4l2check.sh -v 2>&1")
echo "$out"
expect "five checks pass for 640x360" '^5$' "$(grep -c ^ok <<<"$out")"
out=$(sh_root "$T/v4l2check.sh -v 1000 700 NV12 25 2>&1")
expect "the driver changes a size that it does not have" 'FAIL  format: 1280/720 NV12' "$out"
out=$(sh_root "$T/v4l2check.sh -v 1920 1080 NV12 60 2>&1")
expect "1080p: 30 frames per second instead of 60" 'FAIL  120 frames, rate (29|30)' "$out"
expect "error for a missing device" 'Cannot open device|No such file' "$(sh_root "$T/v4l2check.sh /dev/video99 2>&1")"
expect "the driver is unloaded" "^$(tr '\n' ' ' <<<"$before" | xargs) 0\$" \
    "$(tr '\n' ' ' <<<"$(sh_root "ls /dev/video*; lsmod | grep -c ^vivid")" | xargs)"
finish
