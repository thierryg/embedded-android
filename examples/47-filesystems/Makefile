# Makefile - size and speed of the same directory in several file systems.
include ../common.mk

all: bin/fsbench

bin/fsbench: fsbench.c
	@mkdir -p bin
	$(CC) -O2 -Wall -Wextra -static -o $@ $<

# The complete measurement of the chapter: 320 MB of /system, 2 GB in /dev/shm, 10 minutes.
.PHONY: measure
measure: all
	./measure.sh
