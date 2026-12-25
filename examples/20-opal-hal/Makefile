# Makefile - compile the opal HAL of aosp/ with the NDK, to test it on a device that runs.
#
# The sources are the ones of the tree: only the rules of Android.bp are replaced. The service
# is built twice, with the version 1 and with the version 2 of the interface.
PROGS := passthrough
include ../common.mk
include ../19-aidl-service/binder.mk
CFLAGS_EXTRA := $(BINDER_FLAGS)
LDLIBS       := $(BINDER_STUB)

HAL   := aosp/vendor/example/opal/hal
API1  := $(HAL)/aidl/aidl_api/org.example.hardware.opal/1
API2  := $(HAL)/aidl
HASH1 := $(shell cat $(API1)/.hash)
HASH2 := notfrozen
PKG   := org/example/hardware/opal
GEN   := $(AA_WORK)/build/20-opal
GTEST := $(NDK)/sources/third_party/googletest

all: bin/opal-service-v1 bin/opal-service-v2 bin/VtsHalOpalTargetTest
bin/passthrough: | $(BINDER_STUB)

# What Soong does for the modules org.example.hardware.opal-V1-ndk and -V2-ndk. The generated
# header with the version number is the one that service.cpp includes.
$(GEN)/v%/done: | $(BINDER_STUB)
	mkdir -p $(GEN)/v$*/aidl
	$(AIDL) --lang=ndk --structured --stability vintf --min_sdk_version=35 --version $* \
	    --hash $(HASH$*) -I $(API$*) -h $(GEN)/v$* -o $(GEN)/v$* $(API$*)/$(PKG)/*.aidl
	$(call BINDER_FIX,$(GEN)/v$*)
	printf '#pragma once\n#define AIDL_VERSION_ORG_EXAMPLE_HARDWARE_OPAL %s\n' $* \
	    >$(GEN)/v$*/aidl/org.example.hardware.opal.h
	touch $@
$(GEN)/v1/done $(GEN)/v2/done: $(shell find $(HAL)/aidl -name '*.aidl')

# BINDER_STABILITY_SUPPORT is the flag that Soong gives for code of the platform and of the
# vendor: without it, @VintfStability has no effect.
FLAGS = $(CXXFLAGS) -DBINDER_STABILITY_SUPPORT $(BINDER_FLAGS)

bin/opal-service-v%: $(HAL)/default/service.cpp $(GEN)/v%/done
	@mkdir -p bin
	$(NCXX) $(FLAGS) -I$(GEN)/v$* -o $@ $< $(GEN)/v$*/$(PKG)/*.cpp $(BINDER_STUB) -llog

bin/VtsHalOpalTargetTest: $(HAL)/vts/VtsHalOpalTargetTest.cpp $(GEN)/v2/done
	@mkdir -p bin
	$(NCXX) $(FLAGS) -Wno-unused-parameter -I$(GEN)/v2 -I$(GTEST)/include -I$(GTEST) -o $@ $< \
	    $(GEN)/v2/$(PKG)/*.cpp $(GTEST)/src/gtest-all.cc $(GTEST)/src/gtest_main.cc $(BINDER_STUB) -llog

bin/world: ../18-raw-binder/world.c ../18-raw-binder/rawbinder.c
	@mkdir -p bin
	$(NCC) $(CFLAGS) -o $@ $^
all: bin/world

# The policy of the platform and of the HAL, compiled as in the build, on this machine.
sepolicy: ; ./sepolicy.sh

.PHONY: sepolicy
.PRECIOUS: $(GEN)/v%/done
