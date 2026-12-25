/*
 * shared.c - memory shared by file descriptor, with the two mechanisms that replaced those of
 * Android: memfd (instead of ashmem) and the DMA-BUF heaps (instead of ION).
 *
 *   shared memfd      a sealed region: the receiver can read it and never write to it
 *   shared dmabuf     a buffer for hardware, from /dev/dma_heap/system
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <linux/dma-buf.h>
#include <linux/dma-heap.h>
#include <linux/memfd.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <unistd.h>

#ifndef F_SEAL_FUTURE_WRITE
#define F_SEAL_FUTURE_WRITE 0x0010
#endif

#define SIZE (1 << 20)

/* Stop with the reason of the error. */
static void die(const char *what)
{
	fprintf(stderr, "%s: %s\n", what, strerror(errno));
	exit(1);
}

/* Print the lines of a file of /proc/self that contain a word. */
static void show(const char *path, const char *word)
{
	char line[256];
	FILE *f = fopen(path, "r");

	while (f && fgets(line, sizeof(line), f))
		if (strstr(line, word))
			printf("  %s", line);
	if (f)
		fclose(f);
}

/* [snippet:memfd] */
/* What ashmem did: a named region, given to another process, which cannot modify it. */
static void with_memfd(void)
{
	int fd = syscall(SYS_memfd_create, "opal-table", MFD_CLOEXEC | MFD_ALLOW_SEALING);
	char *mine;

	if (fd < 0 || ftruncate(fd, SIZE))
		die("memfd_create");
	mine = mmap(NULL, SIZE, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
	strcpy(mine, "written by the owner");
	/* This mapping stays writable; no later one will be, and the size is fixed. */
	if (fcntl(fd, F_ADD_SEALS, F_SEAL_FUTURE_WRITE | F_SEAL_SHRINK | F_SEAL_GROW | F_SEAL_SEAL))
		die("F_ADD_SEALS");
	if (fork() == 0) {	/* the receiver; between processes, send the fd by Binder */
		char *theirs = mmap(NULL, SIZE, PROT_READ, MAP_SHARED, fd, 0);

		printf("receiver reads: %s\n", theirs);
		if (mmap(NULL, SIZE, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0) == MAP_FAILED)
			printf("receiver cannot map for writing: %s\n", strerror(errno));
		fflush(stdout);
		_exit(0);
	}
	wait(NULL);
	show("/proc/self/maps", "opal-table");
}
/* [/snippet] */

/* [snippet:dmabuf] */
/* What ION did: a buffer that the CPU, the GPU, the display and the codec can share. */
static void with_dmabuf(void)
{
	struct dma_heap_allocation_data request = { .len = SIZE, .fd_flags = O_RDWR | O_CLOEXEC };
	struct dma_buf_sync sync = { .flags = DMA_BUF_SYNC_START | DMA_BUF_SYNC_WRITE };
	int heap = open("/dev/dma_heap/system", O_RDONLY | O_CLOEXEC);
	char path[64], *p;

	if (heap < 0 || ioctl(heap, DMA_HEAP_IOCTL_ALLOC, &request))
		die("/dev/dma_heap/system");
	ioctl(request.fd, DMA_BUF_SET_NAME, "opal-frame");	/* seen by dmabuf_dump */
	p = mmap(NULL, SIZE, PROT_READ | PROT_WRITE, MAP_SHARED, request.fd, 0);
	/* The CPU declares its accesses: the caches are not always coherent with the devices. */
	ioctl(request.fd, DMA_BUF_IOCTL_SYNC, &sync);
	memset(p, 0x80, SIZE);
	sync.flags = DMA_BUF_SYNC_END | DMA_BUF_SYNC_WRITE;
	ioctl(request.fd, DMA_BUF_IOCTL_SYNC, &sync);
/* [/snippet] */

	snprintf(path, sizeof(path), "/proc/self/fdinfo/%d", request.fd);
	show(path, "size:");
	show(path, "exp_name:");
	show(path, "name:\topal");
	printf("  dmabuf_rss: ");
	fflush(stdout);
	show("/proc/self/dmabuf_rss", "");
}

int main(int argc, char **argv)
{
	if (argc == 2 && !strcmp(argv[1], "memfd"))
		with_memfd();
	else if (argc == 2 && !strcmp(argv[1], "dmabuf"))
		with_dmabuf();
	else {
		fprintf(stderr, "usage: shared memfd|dmabuf\n");
		return 2;
	}
	return 0;
}
