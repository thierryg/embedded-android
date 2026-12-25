// SPDX-License-Identifier: GPL-2.0
/*
 * hello.c - the smallest useful module for the kernel of the device: one file in /proc.
 */
#include <linux/module.h>
#include <linux/proc_fs.h>
#include <linux/sched.h>
#include <linux/seq_file.h>
#include <linux/utsname.h>

/* Called for each reading of /proc/opal_hello. */
static int hello_show(struct seq_file *seq, void *unused)
{
	seq_printf(seq, "hello from %s, called by %s (%d)\n",
		   init_utsname()->release, current->comm, task_pid_nr(current));
	return 0;
}

/* insmod: a module that returns an error here is not kept in memory. */
static int __init hello_init(void)
{
	return proc_create_single("opal_hello", 0444, NULL, hello_show) ? 0 : -ENOMEM;
}
module_init(hello_init);

/* rmmod */
static void __exit hello_exit(void)
{
	remove_proc_entry("opal_hello", NULL);
}
module_exit(hello_exit);

MODULE_DESCRIPTION("Smallest module for a GKI kernel");
MODULE_LICENSE("GPL");
