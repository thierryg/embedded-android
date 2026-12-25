# Makefile - a program that crashes, with and without its symbols, and the reader of tombstones.
PROGS := crash
CXXFLAGS := -O1 -g -Wall -Wextra -std=c++20 -Wno-infinite-recursion -Wno-use-after-free -Wno-unknown-warning-option
LDFLAGS := -Wl,--build-id=sha1
include ../common.mk

all: bin/stripped/crash

# What goes to the device: same build identifier, no symbols.
bin/stripped/crash: bin/crash
	@mkdir -p bin/stripped
	$(NDKBIN)/llvm-strip -o $@ $<
