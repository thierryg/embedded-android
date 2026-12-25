#!/bin/bash
# q4.sh - check module alias loading, kernel driver APIs, IIO driver sizes and GPIO config options
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp; grep -rn "modalias_handling" system/core/init/*.cpp system/core/init/README.ueventd.md | head -5; cd ../src/linux-7.3.11; grep -c . drivers/input/misc/pwm-beeper.c; ls Documentation/devicetree/bindings/iio/accel | head -4; grep -rn "blk_mq_alloc_disk\b" include/linux/blk-mq.h | head -1; grep -rn "timer_setup\b" include/linux/timer.h | head -1; grep -rln "ktime_get_ts64\b" include/linux | head; find drivers/iio/accel drivers/iio/light drivers/iio/pressure -name "*.c" | xargs wc -l | awk '$2!="total"{print $1}' | sort -n | awk '{a[NR]=$1} END{print NR, a[int(NR/2)], a[int(NR/4)]}'
zcat ../data/config.gz 2>/dev/null | grep GPIO_SYSFS; grep -E "GPIO_SYSFS|GPIO_CDEV|UIO=|SPI_SPIDEV|I2C_CHARDEV|VFIO=" ../h/gki/kernel_x86_64_dot_config
