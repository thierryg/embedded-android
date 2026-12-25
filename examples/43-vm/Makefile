# Makefile - opalvault.apk: an application, and libopalvault.so, which runs in a virtual machine.
APP := opalvault
SDK := system
CFLAGS_EXTRA := -std=c++20
STUB = $(AA_WORK)/build/vm-stub
LDLIBS = -L$(STUB) -lvm_payload
include ../common.mk

bin/opalvault.apk: $(STUB)/libvm_payload.so

# The NDK does not contain libvm_payload.so: link with a library that has the same symbols.
$(STUB)/libvm_payload.so: stub.c | $(NDK)/source.properties
	@mkdir -p $(STUB)
	$(NCC) -shared -Wl,-soname,libvm_payload.so -o $@ $<
