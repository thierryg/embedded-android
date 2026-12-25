#!/bin/bash
# vv2.sh - capture vivid frames at 25 per second and print buffer timestamps and controls
insmod /vendor_dlkm/lib/modules/vivid.ko node_types=1; sleep 1; D=/dev/video1
v4l2-ctl -d $D --set-fmt-video=width=640,height=360,pixelformat=NV12 --set-parm=25 | tail -2
v4l2-ctl -d $D --stream-mmap=4 --stream-count=6 --verbose 2>&1 | grep dqbuf
v4l2-ctl -d $D --list-ctrls | grep -iE "expos|gain|drop|error|sequence|timestamp" | cut -c1-110
rmmod vivid
