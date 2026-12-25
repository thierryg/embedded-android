// SPDX-License-Identifier: GPL-2.0
/*
 * outside.c - a correct module that cannot be built for the GKI: it calls a function that
 * Linux exports, but that is not in the symbol list of the KMI for x86_64.
 */
#include <linux/module.h>
#include <linux/of.h>

/* Look for a node of the device tree. */
static int __init outside_init(void)
{
	struct device_node *node = of_find_compatible_node(NULL, NULL, "example,opal");

	pr_info("node: %pOF\n", node);
	of_node_put(node);
	return 0;
}
module_init(outside_init);

/* rmmod */
static void __exit outside_exit(void)
{
}
module_exit(outside_exit);

MODULE_DESCRIPTION("Uses a symbol outside of the KMI");
MODULE_LICENSE("GPL");
