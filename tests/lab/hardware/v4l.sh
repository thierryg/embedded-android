#!/bin/bash
# v4l.sh - check which video capture kernel options, device nodes, modules and tools exist
zcat /proc/config.gz | grep -E "CONFIG_(VIDEO_DEV|MEDIA_SUPPORT|MEDIA_CONTROLLER|USB_VIDEO_CLASS|V4L2_LOOPBACK|VIDEO_VIVID|VIDEO_VIMC|VIDEO_V4L2_SUBDEV_API|MEDIA_CAMERA_SUPPORT|V4L_TEST_DRIVERS|MEDIA_UVC|MEDIA_USB_SUPPORT)[= ]"
ls -l /dev/video* /dev/media* /dev/v4l-subdev* 2>&1 | head
find / -name "*vivid*" -o -name "*vimc*" -o -name "uvcvideo*" -o -name "videodev*" 2>/dev/null | grep -v ^/proc | head
which v4l2-ctl media-ctl yavta
cat /sys/fs/f2fs/*/features | head -2
uname -r
