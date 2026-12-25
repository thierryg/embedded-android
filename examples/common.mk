# common.mk - rules shared by the examples. The Makefile of an example sets some of these
# variables, then includes this file:
#
#   PROGS       native programs for Android: NAME.c or NAME.cpp gives bin/NAME
#   HOST_PROGS  programs for this machine:   NAME.c gives bin/NAME
#   APP         a package built without Gradle: AndroidManifest.xml, res/, src/, aidl/, jni/
#               give bin/APP.apk (see app.mk)
#   API         level of the NDK (default 35), LDLIBS for example -lbinder_ndk
#   EXTRA_SRCS  other sources of every program of PROGS
#
#   make         compile into bin/
#   make check   run ./test.sh; a test that needs Android uses the device of cuttlefish/cvd.sh
#   make deps    install the packages          make clean   remove bin/
HERE    := $(dir $(lastword $(MAKEFILE_LIST)))
AA_WORK ?= $(HOME)/android-lab
export AA_WORK
TOOLS   := $(AA_WORK)/tools
NDK     ?= $(TOOLS)/ndk
API     ?= 35
ABI     ?= x86_64
TARGET  := $(ABI)-linux-android$(API)
NDKBIN  := $(NDK)/toolchains/llvm/prebuilt/linux-x86_64/bin
NCC     := $(NDKBIN)/clang --target=$(TARGET)
NCXX    := $(NDKBIN)/clang++ --target=$(TARGET) -static-libstdc++
# -ffile-prefix-map: no path of this machine in the debug information
CFLAGS   ?= -O2 -g -Wall -Wextra -ffile-prefix-map=$(CURDIR)=. -ffile-prefix-map=$(TOOLS)=tools
CXXFLAGS ?= -O2 -g -Wall -Wextra -std=c++20 -ffile-prefix-map=$(CURDIR)=. -ffile-prefix-map=$(TOOLS)=tools

all: $(PROGS:%=bin/%) $(HOST_PROGS:%=bin/%) $(if $(APP),bin/$(APP).apk)

# The compilers are fetched once, when a program for Android is built for the first time.
$(NDK)/source.properties:
	$(HERE)toolchain.sh

C_PROGS   := $(filter $(patsubst %.c,%,$(wildcard *.c)),$(PROGS))
CXX_PROGS := $(filter $(patsubst %.cpp,%,$(wildcard *.cpp)),$(PROGS))

$(C_PROGS:%=bin/%): bin/%: %.c $(EXTRA_SRCS) | $(NDK)/source.properties
	@mkdir -p bin
	$(NCC) $(CFLAGS) $(CFLAGS_EXTRA) $(LDFLAGS) -o $@ $< $(EXTRA_SRCS) $(LDLIBS)

$(CXX_PROGS:%=bin/%): bin/%: %.cpp $(EXTRA_SRCS) | $(NDK)/source.properties
	@mkdir -p bin
	$(NCXX) $(CXXFLAGS) $(CFLAGS_EXTRA) $(LDFLAGS) -o $@ $< $(EXTRA_SRCS) $(LDLIBS)

$(HOST_PROGS:%=bin/%): bin/%: %.c
	@mkdir -p bin
	$(CC) $(CFLAGS) $(CFLAGS_EXTRA) -o $@ $< $(LDLIBS)

ifdef APP
include $(HERE)app.mk
endif

check: all
	@./test.sh

deps:
	$(HERE)../scripts/install-deps.sh --examples

clean:
	rm -rf bin

.PHONY: all check deps clean
.DEFAULT_GOAL := all
