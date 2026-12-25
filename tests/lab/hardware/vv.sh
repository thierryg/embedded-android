#!/bin/bash
# vv.sh - load the vivid module and capture frames with v4l2-ctl
ps -A -o ARGS | grep -i camera | grep -v grep
ls /dev/video*
insmod /vendor_dlkm/lib/modules/vivid.ko n_devs=1 node_types=0x1 ; sleep 1
ls /dev/video* /dev/media* /dev/v4l-subdev* 2>/dev/null
v4l2-ctl --list-devices
D=$(for f in /sys/class/video4linux/video*; do grep -q vivid $f/name && echo /dev/$(basename $f); done | head -1); echo dev=$D
v4l2-ctl -d $D --list-formats-ext | head -30
v4l2-ctl -d $D --get-fmt-video
v4l2-ctl -d $D --set-fmt-video=width=640,height=360,pixelformat=NV12 --stream-mmap=4 --stream-count=60 2>&1 | tail -5
v4l2-ctl -d $D --list-ctrls | head -20
dmesg | grep vivid | tail -4
rmmod vivid; ls /dev/video*; lsmod | grep vivid
