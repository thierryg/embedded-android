# Makefile - a module for the unmodified kernel (GKI) of the device, and a checker of symbols.
include ../common.mk

all: bin/hello.ko

# The kernel tree is prepared once in $AA_WORK/gki (see kernel.sh).
bin/hello.ko: hello.c Kbuild kernel.sh | $(NDK)/source.properties
	./kernel.sh module .
