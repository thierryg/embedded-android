# Makefile - a character driver, its test program for Android and Linux, and a device tree.
include ../common.mk

all: bin/opal.ko bin/opalctl bin/opalctl-linux bin/opal.dtb

# For the unmodified kernel of the device; see ../45-gki-module/kernel.sh.
bin/opal.ko: opal.c opal_ioctl.h Kbuild ../45-gki-module/kernel.sh | $(NDK)/source.properties
	../45-gki-module/kernel.sh module .

bin/opalctl: opalctl.c opal_ioctl.h | $(NDK)/source.properties
	@mkdir -p bin
	$(NCC) $(CFLAGS) -o $@ opalctl.c

bin/opalctl-linux: opalctl.c opal_ioctl.h
	@mkdir -p bin
	$(CC) $(CFLAGS) -static -o $@ opalctl.c

bin/opal.dtb: opal.dts
	@mkdir -p bin
	dtc -I dts -O dtb -o $@ $<

# For another kernel:  make linux KDIR=/lib/modules/$(uname -r)/build
.PHONY: linux
linux:
	$(MAKE) -C $(KDIR) M=$(CURDIR) modules
