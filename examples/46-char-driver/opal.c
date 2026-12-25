// SPDX-License-Identifier: GPL-2.0
/*
 * opal.c - a complete character driver for Linux 6.18 and later.
 *
 * The fictional opal device produces a measurement at a regular period. A high-resolution
 * timer plays the part of its interrupt line, so the driver runs anywhere: in a virtual
 * machine, or in the kernel of an Android device (it uses only symbols of the GKI list).
 *
 *   /dev/opal                       read() and poll() for the samples, ioctl() for the setup
 *   .../opal.0/period_us, overruns  the same setup, and the counter of losses, in sysfs
 */
#include <linux/compat.h>
#include <linux/fs.h>
#include <linux/hrtimer.h>
#include <linux/kfifo.h>
#include <linux/miscdevice.h>
#include <linux/module.h>
#include <linux/mod_devicetable.h>
#include <linux/mutex.h>
#include <linux/platform_device.h>
#include <linux/poll.h>
#include <linux/property.h>
#include <linux/sysfs.h>
#include <linux/uaccess.h>
#include <linux/wait.h>

#include "opal_ioctl.h"

#define OPAL_FIFO	64	/* samples kept for a slow reader; a power of two */
#define OPAL_MIN_US	100
#define OPAL_MAX_US	1000000

/* [snippet:state] */
/* The state of one device; every callback finds it with container_of() or drvdata. */
struct opal {
	struct miscdevice misc;
	struct hrtimer timer;		/* stands for the interrupt of the device */
	wait_queue_head_t wait;		/* the readers sleep here */
	spinlock_t lock;		/* fifo, seq, overruns: shared with the interrupt */
	DECLARE_KFIFO(fifo, struct opal_sample, OPAL_FIFO);
	u32 seq;
	u32 overruns;
	struct mutex mutex;		/* period_us and users: process context only */
	u32 period_us;
	unsigned int users;
};
/* [/snippet] */

/* [snippet:irq] */
/*
 * The "interrupt": it must not sleep. It stores one sample, or counts a loss when the reader
 * is too slow, and wakes the readers.
 */
static enum hrtimer_restart opal_tick(struct hrtimer *timer)
{
	struct opal *opal = container_of(timer, struct opal, timer);
	struct opal_sample sample = { .time_ns = ktime_get_boottime_ns() };
	unsigned long flags;

	spin_lock_irqsave(&opal->lock, flags);
	sample.seq = opal->seq++;
	sample.value = abs((int)(sample.seq % 200) - 100);	/* a triangle, easy to check */
	if (!kfifo_put(&opal->fifo, sample))
		opal->overruns++;
	spin_unlock_irqrestore(&opal->lock, flags);

	wake_up_interruptible(&opal->wait);
	hrtimer_forward_now(timer, us_to_ktime(READ_ONCE(opal->period_us)));
	return HRTIMER_RESTART;
}
/* [/snippet] */

/* Change the period; called with a value that comes from user space, so it is checked. */
static int opal_set_period(struct opal *opal, u32 period_us)
{
	if (period_us < OPAL_MIN_US || period_us > OPAL_MAX_US)
		return -EINVAL;
	guard(mutex)(&opal->mutex);
	WRITE_ONCE(opal->period_us, period_us);
	return 0;
}

/* The misc layer has stored the address of our miscdevice in private_data. */
static struct opal *to_opal(struct file *file)
{
	return container_of(file->private_data, struct opal, misc);
}

/* [snippet:open] */
/* The device works only while somebody uses it: on a phone, a timer at rest is battery. */
static int opal_open(struct inode *inode, struct file *file)
{
	struct opal *opal = to_opal(file);

	scoped_guard(mutex, &opal->mutex) {
		if (!opal->users++) {
			scoped_guard(spinlock_irqsave, &opal->lock)
				kfifo_reset(&opal->fifo);
			hrtimer_start(&opal->timer, us_to_ktime(opal->period_us), HRTIMER_MODE_REL);
		}
	}
	return stream_open(inode, file);	/* no position: neither seek nor pread */
}

/* Last close() of a file, also when its process dies. */
static int opal_release(struct inode *inode, struct file *file)
{
	struct opal *opal = to_opal(file);

	guard(mutex)(&opal->mutex);
	if (!--opal->users)
		hrtimer_cancel(&opal->timer);	/* waits for a running opal_tick() */
	return 0;
}
/* [/snippet] */

/* [snippet:read] */
/* Give whole samples: as many as are ready and as fit, at least one; wait when there is none. */
static ssize_t opal_read(struct file *file, char __user *buf, size_t size, loff_t *pos)
{
	struct opal *opal = to_opal(file);
	size_t done = 0;

	if (size < sizeof(struct opal_sample))
		return -EINVAL;
	while (!done) {
		struct opal_sample sample;

		if (kfifo_is_empty(&opal->fifo)) {
			if (file->f_flags & O_NONBLOCK)
				return -EAGAIN;
			/* A signal ends the wait: -ERESTARTSYS lets the kernel restart read(). */
			if (wait_event_interruptible(opal->wait, !kfifo_is_empty(&opal->fifo)))
				return -ERESTARTSYS;
		}
		while (size - done >= sizeof(sample) &&
		       kfifo_out_spinlocked(&opal->fifo, &sample, 1, &opal->lock)) {
			if (copy_to_user(buf + done, &sample, sizeof(sample)))
				return done ?: -EFAULT;
			done += sizeof(sample);
		}
	}
	return done;
}
/* [/snippet] */

/* select(), poll(), epoll: say if read() would return at once. */
static __poll_t opal_poll(struct file *file, poll_table *table)
{
	struct opal *opal = to_opal(file);

	poll_wait(file, &opal->wait, table);
	return kfifo_is_empty(&opal->fifo) ? 0 : EPOLLIN | EPOLLRDNORM;
}

/* [snippet:ioctl] */
/* Setup. Every value from user space is copied once, then checked, reserved fields included. */
static long opal_ioctl(struct file *file, unsigned int cmd, unsigned long arg)
{
	struct opal *opal = to_opal(file);
	void __user *user = (void __user *)arg;
	struct opal_config config = { };

	switch (cmd) {
	case OPAL_IOC_GET_CONFIG:
		config.period_us = READ_ONCE(opal->period_us);
		return copy_to_user(user, &config, sizeof(config)) ? -EFAULT : 0;
	case OPAL_IOC_SET_CONFIG:
		if (copy_from_user(&config, user, sizeof(config)))
			return -EFAULT;
		return config.flags ? -EINVAL : opal_set_period(opal, config.period_us);
	default:
		return -ENOTTY;
	}
}

static const struct file_operations opal_fops = {
	.owner = THIS_MODULE,		/* an open file keeps the module in memory */
	.open = opal_open,
	.release = opal_release,
	.read = opal_read,
	.poll = opal_poll,
	.unlocked_ioctl = opal_ioctl,
	.compat_ioctl = compat_ptr_ioctl,	/* 32-bit processes, same structures */
};
/* [/snippet] */

/* sysfs: one value per file. The files exist before the uevent that announces the device. */
static ssize_t period_us_show(struct device *dev, struct device_attribute *attr, char *buf)
{
	struct opal *opal = dev_get_drvdata(dev);

	return sysfs_emit(buf, "%u\n", READ_ONCE(opal->period_us));
}

/* The write side of period_us. */
static ssize_t period_us_store(struct device *dev, struct device_attribute *attr,
			       const char *buf, size_t count)
{
	u32 value;
	int ret = kstrtou32(buf, 0, &value);

	return ret ?: opal_set_period(dev_get_drvdata(dev), value) ?: count;
}
static DEVICE_ATTR_RW(period_us);

/* The number of samples lost since the module was loaded. */
static ssize_t overruns_show(struct device *dev, struct device_attribute *attr, char *buf)
{
	struct opal *opal = dev_get_drvdata(dev);

	return sysfs_emit(buf, "%u\n", READ_ONCE(opal->overruns));
}
static DEVICE_ATTR_RO(overruns);

static struct attribute *opal_attrs[] = {
	&dev_attr_period_us.attr,
	&dev_attr_overruns.attr,
	NULL
};
ATTRIBUTE_GROUPS(opal);

/* [snippet:probe] */
/* Undo misc_register(); devm calls it when the device goes, before the memory is freed. */
static void opal_deregister(void *misc)
{
	misc_deregister(misc);
}

/* Called once for each device whose "compatible" string or name matches the driver. */
static int opal_probe(struct platform_device *pdev)
{
	struct device *dev = &pdev->dev;
	struct opal *opal = devm_kzalloc(dev, sizeof(*opal), GFP_KERNEL);
	int ret;

	if (!opal)
		return -ENOMEM;
	platform_set_drvdata(pdev, opal);
	spin_lock_init(&opal->lock);
	mutex_init(&opal->mutex);
	init_waitqueue_head(&opal->wait);
	INIT_KFIFO(opal->fifo);
	hrtimer_setup(&opal->timer, opal_tick, CLOCK_MONOTONIC, HRTIMER_MODE_REL);
	/*
	 * A driver of real hardware does the following here:
	 *   opal->regs = devm_platform_ioremap_resource(pdev, 0);
	 *   opal->clk  = devm_clk_get_enabled(dev, NULL);
	 *   irq        = platform_get_irq(pdev, 0);
	 *   ret        = devm_request_irq(dev, irq, opal_irq, 0, dev_name(dev), opal);
	 */
	opal->period_us = 10000;
	device_property_read_u32(dev, "example,period-us", &opal->period_us);
	if (opal->period_us < OPAL_MIN_US || opal->period_us > OPAL_MAX_US)
		return dev_err_probe(dev, -EINVAL, "bad period %u\n", opal->period_us);

	opal->misc = (struct miscdevice) {
		.minor = MISC_DYNAMIC_MINOR,
		.name = "opal",
		.fops = &opal_fops,
		.parent = dev,
	};
	ret = misc_register(&opal->misc);	/* from here, open() can be called */
	if (ret)
		return dev_err_probe(dev, ret, "cannot register the device\n");
	dev_info(dev, "period %u us\n", opal->period_us);
	return devm_add_action_or_reset(dev, opal_deregister, &opal->misc);
}

static const struct of_device_id opal_of_match[] = {
	{ .compatible = "example,opal" },
	{ }
};
MODULE_DEVICE_TABLE(of, opal_of_match);		/* the alias used to load the module */

static struct platform_driver opal_driver = {
	.probe = opal_probe,
	.driver = {
		.name = "opal",
		.of_match_table = opal_of_match,
		.dev_groups = opal_groups,
		/* No unbind through sysfs: the memory would go while a file is open. */
		.suppress_bind_attrs = true,
	},
};
/* [/snippet] */

static bool simulate = true;
module_param(simulate, bool, 0444);
MODULE_PARM_DESC(simulate, "create a device; set to 0 when the device tree describes one");
static struct platform_device *simulated;

/* Load the driver, and create the device that a device tree would describe. */
static int __init opal_init(void)
{
	static const struct property_entry properties[] = {
		PROPERTY_ENTRY_U32("example,period-us", 5000),
		{ }
	};
	const struct platform_device_info info = {
		.name = "opal", .id = 0, .properties = properties,
	};
	int ret = platform_driver_register(&opal_driver);

	if (ret || !simulate)
		return ret;
	simulated = platform_device_register_full(&info);
	if (IS_ERR(simulated)) {
		platform_driver_unregister(&opal_driver);
		return PTR_ERR(simulated);
	}
	return 0;
}
module_init(opal_init);

/* Unload; the kernel refuses while /dev/opal is open. */
static void __exit opal_exit(void)
{
	platform_device_unregister(simulated);
	platform_driver_unregister(&opal_driver);
}
module_exit(opal_exit);

MODULE_DESCRIPTION("Example of a character driver");
MODULE_AUTHOR("Embedded Android");
MODULE_LICENSE("GPL");
