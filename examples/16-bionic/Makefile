# Makefile - the C library of Android, seen from programs.
PROGS := namespaces libc mistakes
CFLAGS_EXTRA := -D_FORTIFY_SOURCE=2
include ../common.mk

all: bin/libc-glibc bin/libc-4k bin/hello-bionic bin/hello-glibc

# The same source with the C library of this machine, static: Android has no ld-linux.so.
# glibc warns that a static program cannot load its NSS modules: this is what we want to see.
bin/libc-glibc: libc.c
	@mkdir -p bin
	$(CC) $(CFLAGS) -static -o $@ $< 2>/dev/null

# The NDK aligns the segments to 16 KB (since r28); older builds use 4 KB.
bin/libc-4k: libc.c | $(NDK)/source.properties
	@mkdir -p bin
	$(NCC) $(CFLAGS) -Wl,-z,max-page-size=4096 -o $@ $<

bin/hello-bionic bin/hello-glibc: bin/hello-%: hello.c | $(NDK)/source.properties
	@mkdir -p bin
	$(if $(filter glibc,$*),$(CC),$(NCC)) -Os -s -static -o $@ $<

# Optional, with the package musl-tools
musl: libc.c hello.c
	musl-gcc -O2 -static -o bin/libc-musl libc.c
	musl-gcc -Os -s -static -o bin/hello-musl hello.c
.PHONY: musl
