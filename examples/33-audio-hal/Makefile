# Makefile - a client of the audio HAL. The AIDL files come from AOSP (fetch.sh), and the stubs
# that the compiler aidl generates from them are compiled into a library.
PROGS := halplay
GEN   := $(or $(AA_WORK),$(HOME)/android-lab)/build/audio-hal
STUBS := $(GEN)/libstubs.a
EXTRA_SRCS   := $(STUBS)
CFLAGS_EXTRA := -I$(GEN)/gen/include
LDLIBS       := -lbinder_ndk -ldl
include ../common.mk

bin/halplay: fmq.h

$(GEN)/done: fetch.sh | $(NDK)/source.properties
	./fetch.sh $(GEN)

$(STUBS): stubs.sh $(GEN)/done
	./stubs.sh $(GEN) $(NCXX) -std=c++20 -O1 -w -I$(GEN)/gen/include
	$(NDKBIN)/llvm-ar rcs $@ $$(find $(GEN)/gen -name '*.o')
