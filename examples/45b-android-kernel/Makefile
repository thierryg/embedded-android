# Makefile - what Android adds to Linux: memfd and DMA-BUF heaps, a vendor hook, a comparison tool.
PROGS := shared
include ../common.mk

GKI := ../45-gki-module/kernel.sh

all: bin/gki.log

# For the kernel of the device the link must fail: the hook is not in the symbol list of x86_64.
bin/gki.log: hook/meminfo_hook.c hook/Kbuild | $(NDK)/source.properties
	@mkdir -p bin
	! $(GKI) module hook > $@ 2>&1
	grep undefined $@
	rm -rf hook/bin

# For the small kernel of ack-kernel.sh, which has every hook. The first time: 3 to 10 minutes.
.PHONY: hook
hook: bin/meminfo_hook.ko
bin/meminfo_hook.ko: hook/meminfo_hook.c hook/Kbuild ack-kernel.sh ack.config | $(NDK)/source.properties
	@mkdir -p bin/hook
	./ack-kernel.sh
	$(MAKE) -s -C $(AA_WORK)/ackkernel LLVM=$(NDKBIN)/ HOSTCC=gcc HOSTLD=ld HOSTAR=ar \
	    M=$(CURDIR)/hook MO=$(CURDIR)/bin/hook modules
	cp bin/hook/meminfo_hook.ko $@
