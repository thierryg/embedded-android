# Makefile - an AIDL service: the interfaces become C++ with the compiler of AOSP, then the
# server and the client are compiled with the NDK.
PROGS :=
APP   := opalmeter
SDK   := system
include ../common.mk
include binder.mk

GEN   := $(AA_WORK)/build/19-aidl
FILES := $(wildcard aidl/org/example/opal/*.aidl)
NAMES := $(notdir $(FILES:.aidl=))

all: bin/meterd bin/meter

# One .cpp and three headers for each .aidl file; the headers go to aidl/PACKAGE/.
$(GEN)/done: $(FILES) | $(BINDER_STUB)
	mkdir -p $(GEN)
	$(AIDL) --lang=ndk --structured --min_sdk_version=35 -I aidl -h $(GEN) -o $(GEN) $(FILES)
	$(call BINDER_FIX,$(GEN))
	touch $@

bin/meterd bin/meter: bin/%: %.cpp $(GEN)/done
	@mkdir -p bin
	$(NCXX) $(CXXFLAGS) $(BINDER_FLAGS) -I$(GEN) -o $@ $< $(NAMES:%=$(GEN)/org/example/opal/%.cpp) \
	    $(BINDER_STUB) -llog

# The four languages, to read what the compiler generates: see bin/generated/.
generated: $(FILES)
	for lang in java ndk cpp rust; do mkdir -p bin/generated/$$lang; done
	$(AIDL) --lang=java --min_sdk_version=35 -I aidl -o bin/generated/java $(FILES)
	$(AIDL) --lang=rust --structured -I aidl -o bin/generated/rust $(FILES)
	for lang in cpp ndk; do \
	    $(AIDL) --lang=$$lang --structured -I aidl -h bin/generated/$$lang -o bin/generated/$$lang $(FILES); done
	find bin/generated -type f | xargs wc -l | tail -1

.PHONY: generated
