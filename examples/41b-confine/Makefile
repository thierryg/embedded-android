# Makefile - a program that confines itself, and a security module in BPF for one cgroup.
PROGS := confine
include ../common.mk

all: bin/gate bin/gate.bpf.o

bin/gate: bpf/gate.c | $(NDK)/source.properties
	@mkdir -p bin
	$(NCC) $(CFLAGS) $(LDFLAGS) -o $@ $<

# The same compiler, for the virtual processor of BPF.
bin/gate.bpf.o: bpf/gate.bpf.c | $(NDK)/source.properties
	@mkdir -p bin
	$(NDKBIN)/clang --target=bpf -O2 -Wall -Wextra -c -o $@ $<
