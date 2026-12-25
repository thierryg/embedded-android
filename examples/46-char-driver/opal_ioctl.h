/* SPDX-License-Identifier: GPL-2.0 WITH Linux-syscall-note */
/*
 * opal_ioctl.h - the interface between the opal driver and user space.
 *
 * Fixed-size types and explicit padding: the layout is the same for a 32-bit and a 64-bit
 * process, so the driver needs no translation (compat_ptr_ioctl).
 */
#ifndef OPAL_IOCTL_H
#define OPAL_IOCTL_H

#include <linux/ioctl.h>
#include <linux/types.h>

/* [snippet:uapi] */
/* One measurement; read() returns an array of them. */
struct opal_sample {
	__u64 time_ns;		/* CLOCK_BOOTTIME, like the sensors of Android */
	__s32 value;
	__u32 seq;		/* a hole in the sequence means lost samples */
};

struct opal_config {
	__u32 period_us;	/* 100 to 1000000 */
	__u32 flags;		/* must be zero: reserved for later versions */
};

#define OPAL_IOC_GET_CONFIG	_IOR('o', 0x40, struct opal_config)
#define OPAL_IOC_SET_CONFIG	_IOW('o', 0x41, struct opal_config)
/* [/snippet] */

#endif
