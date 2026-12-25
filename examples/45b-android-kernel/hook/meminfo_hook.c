// SPDX-License-Identifier: GPL-2.0
/*
 * meminfo_hook.c - the smallest user of a vendor hook: it adds a line to /proc/meminfo.
 *
 * SoC vendors use this hook to count the memory of their own allocators. The kernel calls it at the
 * end of meminfo_proc_show() (fs/proc/meminfo.c).
 */
#include <linux/module.h>
#include <linux/seq_file.h>
#include <trace/hooks/mm.h>

/* [snippet:hook] */
/* Called by the kernel for each read of /proc/meminfo; "data" is the pointer given below. */
static void opal_meminfo(void *data, struct seq_file *m)
{
	unsigned long *kilobytes = data;

	seq_printf(m, "OpalBuffers:    %8lu kB\n", *kilobytes);
}

static unsigned long opal_kilobytes = 42;

/* Attach the function to the hook. */
static int __init opal_init(void)
{
	return register_trace_android_vh_meminfo_proc_show(opal_meminfo, &opal_kilobytes);
}

/* Detach it, and wait for the processors that are still inside. */
static void __exit opal_exit(void)
{
	unregister_trace_android_vh_meminfo_proc_show(opal_meminfo, &opal_kilobytes);
	tracepoint_synchronize_unregister();
}
/* [/snippet] */
module_init(opal_init);
module_exit(opal_exit);

MODULE_DESCRIPTION("Example of an Android vendor hook");
MODULE_AUTHOR("Embedded Android");
MODULE_LICENSE("GPL");
