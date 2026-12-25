/* propdump.c - read the system properties without libc: map the files of /dev/__properties__
 * and walk the trie that init maintains in them.
 *
 * usage: propdump FILE...        for example /dev/__properties__/u:object_r:build_prop:s0
 *
 * Each file holds the properties of one SELinux type (bionic/libc/system_properties):
 *   header   128 bytes: bytes used, serial, magic "PROP", version
 *   data     nodes of a trie (one level per word between dots; the words of a level form a
 *            binary tree) and prop_info records: serial, 92 bytes of value, name
 * All links are offsets from the start of the data, because each process maps the file at
 * its own address.
 */
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

#define AREA_MAGIC 0x504f5250u	/* "PROP" */
#define LONG_FLAG (1u << 16)	/* the value is longer than 91 bytes, and stored elsewhere */
#define VALUE_MAX 92

/* The header of a file. */
struct area {
	uint32_t bytes_used, serial, magic, version, reserved[28];
	char data[];
};

/* A node of the trie. */
struct node {
	uint32_t namelen, prop, left, right, children;
	char name[];
};

/* A property. The low bit of the serial means "being written"; its high byte is the length. */
struct info {
	uint32_t serial;
	union {
		char value[VALUE_MAX];
		struct {
			char error[56];		/* what old programs read instead of the value */
			uint32_t offset;	/* of the value, from the start of this record */
		} longer;
	};
	char name[];
};

static const struct area *area;
static size_t area_size;
static unsigned int count;

/* at: turn an offset into a pointer, or NULL when it leaves the file. */
static const void *at(uint32_t offset, size_t size)
{
	if (sizeof(*area) + offset + size > area_size)
		return NULL;
	return area->data + offset;
}

/* [snippet:walk] */
/* walk: print the properties of a node, of its two neighbors, and of its children, in order. */
static void walk(uint32_t offset, int depth)
{
	const struct node *node = at(offset, sizeof(*node));
	const struct info *info;

	if (!node || depth > 200)
		return;
	if (node->left)
		walk(node->left, depth + 1);
	info = node->prop ? at(node->prop, sizeof(*info)) : NULL;
	if (info) {
		int is_long = (info->serial & LONG_FLAG) != 0;
		const char *value = is_long ? (const char *)info + info->longer.offset : info->value;

		printf("%-44s serial 0x%08x %s[%.60s]\n", info->name, info->serial, is_long ? "long " : "", value);
		count++;
	}
	if (node->children)
		walk(node->children, depth + 1);
	if (node->right)
		walk(node->right, depth + 1);
}
/* [/snippet] */

/* dump: map one file, check its header, and walk it from the root, which is at offset 0. */
static int dump(const char *path)
{
	int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
	struct stat st;

	if (fd < 0 || fstat(fd, &st) < 0 || (size_t)st.st_size < sizeof(*area)) {
		perror(path);
		if (fd >= 0)
			close(fd);
		return 1;
	}
	area_size = st.st_size;
	area = mmap(NULL, area_size, PROT_READ, MAP_SHARED, fd, 0);
	close(fd);
	if (area == MAP_FAILED) {
		perror("mmap");
		return 1;
	}
	if (area->magic != AREA_MAGIC) {
		fprintf(stderr, "%s: not a property area\n", path);
		munmap((void *)area, area_size);
		return 1;
	}
	count = 0;
	walk(0, 0);
	printf("%s: %u properties, %u of %zu bytes used, serial %u\n", strrchr(path, '/') ? strrchr(path, '/') + 1 : path,
	       count, area->bytes_used, area_size - sizeof(*area), area->serial);
	munmap((void *)area, area_size);
	return 0;
}

/* main: dump each file of the command line. */
int main(int argc, char **argv)
{
	int failed = 0;

	if (argc < 2) {
		fprintf(stderr, "usage: propdump FILE...\n");
		return 1;
	}
	for (int i = 1; i < argc; i++)
		failed |= dump(argv[i]);
	return failed;
}
