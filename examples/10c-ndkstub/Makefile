# Makefile - make stub libraries from .map.txt files, and link programs with them.
#
#   bin/stub/liblog.so    the stub of liblog with the system API, for logtail
#   bin/stub/libopal.so   the stub that a partner receives with opal.h, for client
#   bin/libopal.so        the real library, which only the device has
include ../common.mk
all: bin/logtail bin/client bin/libopal.so
ARCH_x86_64 := x86_64
ARCH_aarch64 := arm64
ARCH := $(ARCH_$(ABI))

# The flags that Soong uses for a stub (build/soong/cc/ndk_library.go).
# [snippet:stub]
STUB_FLAGS := -std=c11 -fno-builtin -nostdlib -shared -Wno-incompatible-library-redeclaration \
	-Wno-builtin-requires-header -Wno-invalid-noreturn

bin/stub/%.so: %.map.txt mapstub.py | $(NDK)/source.properties
	@mkdir -p bin/stub
	./mapstub.py --api $(API) --arch $(ARCH) $(SURFACE) $< bin/stub/$*
	$(NCC) $(STUB_FLAGS) -Wl,-soname,$*.so -Wl,--version-script,bin/stub/$*.map \
		-o $@ bin/stub/$*.c
# [/snippet]
bin/stub/liblog.so: SURFACE := --systemapi

bin/logtail: logtail.c bin/stub/liblog.so
	$(NCC) $(CFLAGS) -o $@ $< -Lbin/stub -llog

# The real library is linked with the whole map: opal_secret(), which is not in it, stays hidden.
bin/libopal.so: libopal.c opal.h libopal.map.txt
	@mkdir -p bin
	$(NCC) $(CFLAGS) -fPIC -shared -Wl,-soname,libopal.so \
		-Wl,--version-script,libopal.map.txt -o $@ $<

# The client also runs on level 34, so its calls to functions of level 35 are weak and guarded.
bin/client: client.c opal.h bin/stub/libopal.so
	$(NCC) $(CFLAGS) -D__ANDROID_UNAVAILABLE_SYMBOLS_ARE_WEAK__ -Werror=unguarded-availability \
		--target=$(ABI)-linux-android34 -o $@ $< -Lbin/stub -lopal
