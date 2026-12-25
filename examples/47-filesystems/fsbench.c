/*
 * fsbench.c - three measurements of a mounted file system. Static program, run in the small
 * virtual machine of bench.sh; it also runs in Android, as root.
 *
 *   fsbench read DIR             read every file once: size, throughput, processor time
 *   fsbench random DIR COUNT     COUNT reads of 4 KB at random places: mean latency
 *   fsbench sync FILE COUNT DISK COUNT writes of 4 KB, each followed by fsync(): what reaches DISK
 *   fsbench attach N             attach the flash device mtdN to UBI, like ubiattach
 *   fsbench mount TYPE DEVICE    mount on /mnt, read-only: duration
 *
 * The caches of the kernel are emptied before each measurement. "read" and "random" measure
 * three times and print the best result: the other work of the machine can only add time.
 */
#define _GNU_SOURCE
#include <fcntl.h>
#include <ftw.h>
#include <mtd/ubi-user.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mount.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#define MAX_FILES 20000

static char *files[MAX_FILES];
static off_t sizes[MAX_FILES];
static int n_files;
static char buffer[1 << 17] __attribute__((aligned(4096)));

/* The time in seconds. */
static double now(void)
{
	struct timespec t;

	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec + t.tv_nsec / 1e9;
}

/* The time spent by all the processors outside of idle, kernel threads included, in seconds. */
static double busy(void)
{
	unsigned long long v[8] = { 0 };
	FILE *f = fopen("/proc/stat", "r");

	if (!f || fscanf(f, "cpu %llu %llu %llu %llu %llu %llu %llu %llu", v, v + 1, v + 2, v + 3,
			 v + 4, v + 5, v + 6, v + 7) != 8)
		exit(1);
	fclose(f);
	return (double)(v[0] + v[1] + v[2] + v[5] + v[6]) / sysconf(_SC_CLK_TCK);
}

/* Empty the page cache, and the caches of names and inodes. */
static void drop_caches(void)
{
	int fd;

	sync();
	fd = open("/proc/sys/vm/drop_caches", O_WRONLY);
	if (fd < 0 || write(fd, "3", 1) != 1)
		perror("drop_caches");
	close(fd);
}

/* Called by nftw() for each entry: keep the regular files. */
static int add_file(const char *path, const struct stat *st, int type, struct FTW *ftw)
{
	(void)ftw;
	if (type == FTW_F && S_ISREG(st->st_mode) && n_files < MAX_FILES) {
		files[n_files] = strdup(path);
		sizes[n_files++] = st->st_size;
	}
	return 0;
}

/* Read all the files, one after the other. */
static void read_all(void)
{
	double best = 1e9, best_cpu = 0, total = 0;
	ssize_t size;

	for (int run = 0; run < 3; run++) {
		double start, cpu;

		drop_caches();
		start = now(), cpu = busy(), total = 0;
		for (int i = 0; i < n_files; i++) {
			int fd = open(files[i], O_RDONLY);

			while ((size = read(fd, buffer, sizeof(buffer))) > 0)
				total += size;
			if (size < 0)
				perror(files[i]);
			close(fd);
		}
		start = now() - start;
		if (start < best)
			best = start, best_cpu = busy() - cpu;
	}
	printf("read %.0f MB, %.0f MB/s, cpu %.0f ms\n", total / 1e6, total / 1e6 / best,
	       best_cpu * 1000);
}

/* Read pages at random places; without read-ahead, like the page faults of a program. */
static void read_random(int count)
{
	double best = 1e9;

	for (int run = 0; run < 3; run++) {
		unsigned int seed = 1;
		double start;

		drop_caches();
		start = now();
		for (int i = 0; i < count; i++) {
			int f = rand_r(&seed) % n_files, fd;
			off_t page = sizes[f] / 4096 ? rand_r(&seed) % (sizes[f] / 4096) : 0;

			fd = open(files[f], O_RDONLY);
			posix_fadvise(fd, 0, 0, POSIX_FADV_RANDOM);
			if (pread(fd, buffer, 4096, page * 4096) < 0)
				perror(files[f]);
			close(fd);
		}
		start = now() - start;
		if (start < best)
			best = start;
	}
	printf("random %.0f us\n", best * 1e6 / count);
}

/* The number of bytes written to a disk since the boot (see Documentation/block/stat.rst). */
static double written(const char *disk)
{
	unsigned long long sectors = 0;
	char path[100];
	FILE *f;

	snprintf(path, sizeof(path), "/sys/class/block/%s/stat", disk);
	f = fopen(path, "r");
	if (!f || fscanf(f, "%*u %*u %*u %*u %*u %*u %llu", &sectors) != 1)
		exit(1);
	fclose(f);
	return sectors * 512.0;
}

/* Small synchronous writes, like those of a badly written log. */
static void write_sync(const char *path, int count, const char *disk)
{
	int fd = open(path, O_CREAT | O_TRUNC | O_WRONLY, 0600);
	double before, start = now();

	sync();
	before = written(disk);
	memset(buffer, 0x5a, sizeof(buffer));
	for (int i = 0; i < count; i++)
		if (write(fd, buffer, 4096) != 4096 || fsync(fd))
			perror(path);
	printf("sync %d x 4 KB, %.1f KB written per write, %.0f us\n", count,
	       (written(disk) - before) / 1024 / count, (now() - start) * 1e6 / count);
	close(fd);
}

/* UBI reads the headers of all the erase blocks, then /dev/ubi0 and its volumes exist. */
static void attach(int mtd)
{
	struct ubi_attach_req request = { .ubi_num = 0, .mtd_num = mtd };
	int fd = open("/dev/ubi_ctrl", O_RDONLY);
	double start = now();

	if (ioctl(fd, UBI_IOCATT, &request))
		perror("UBI_IOCATT");
	printf("attach %.0f ms\n", (now() - start) * 1000);
	close(fd);
}

int main(int argc, char **argv)
{
	if (argc < 3) {
		fprintf(stderr, "usage: fsbench read|random|sync|attach|mount ...\n");
		return 2;
	}
	if (!strcmp(argv[1], "sync")) {
		write_sync(argv[2], atoi(argv[3]), argv[4]);
		return 0;
	}
	if (!strcmp(argv[1], "attach")) {
		attach(atoi(argv[2]));
		return 0;
	}
	if (!strcmp(argv[1], "mount")) {
		double start = now();

		if (mount(argv[3], "/mnt", argv[2], MS_RDONLY, NULL))
			perror("mount");
		printf("mount %.1f ms\n", (now() - start) * 1000);
		return 0;
	}
	nftw(argv[2], add_file, 32, FTW_PHYS);
	if (!strcmp(argv[1], "read"))
		read_all();
	else
		read_random(argc > 3 ? atoi(argv[3]) : 1000);
	return 0;
}
