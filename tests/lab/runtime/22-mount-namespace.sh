#!/bin/bash
# 22-mount-namespace.sh - device, root: what an application sees of /data and /storage
A=$(pidof com.android.inputmethod.latin); echo "pid $A"
nsenter -t $A -m ls -Z /data/data /data/user /data/user/0 /data/user_de/0 /data/misc/profiles/cur/0 2>&1 | head -30
grep -E " /(data|storage|mnt|apex|sys)" /proc/$A/mountinfo | cut -d" " -f4- | grep -vE "apex|/sys/" | cut -c1-150 | head -30
ls /data/data | wc -l
nsenter -t $(pidof zygote64) -m ls /data/data | wc -l
