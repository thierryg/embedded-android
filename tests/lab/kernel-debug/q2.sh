#!/bin/bash
# q2.sh - check which old and new driver APIs still exist in the Linux 7.3 headers
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/src/linux-7.3.11
for s in register_chrdev do_gettimeofday interruptible_sleep_on init_timer register_blkdev blk_init_queue add_mtd_partitions mtd_device_register register_framebuffer check_mem_region ioremap_nocache create_proc_entry proc_create kernel_thread hrtimer_init class_create devm_led_classdev_register devm_iio_device_register gpio_request ether_setup lock_kernel access_ok kmalloc_obj ioremap; do printf "%-28s %s\n" $s "$(grep -rwn "$s" include/linux include/linux/iio arch/x86/include/asm/uaccess.h include/linux/mtd include/asm-generic/uaccess.h 2>/dev/null | grep -v '^\S*:\s*\*' | head -1 | cut -c1-110)"; done
grep -n "void (\*remove)\|int (\*remove)" include/linux/platform_device.h; ls drivers/staging | tr '\n' ' '
grep -n "GPIO_CDEV_V1\|GPIO_SYSFS$" -A3 drivers/gpio/Kconfig | head -20
