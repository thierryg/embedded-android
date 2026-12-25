# binder.mk - what a native AIDL service needs and the NDK does not contain. Include it after
# common.mk; it is also used by ../20-opal-hal.
#
#   BINDER_FLAGS   directories of the headers
#   BINDER_STUB    a library to link with, never copied to the device
#
# The NDK has the C interface of libbinder_ndk for applications. The C++ classes used by the
# generated code, and the functions reserved for the platform (AServiceManager_addService()...),
# are in frameworks/native/libs/binder/ndk: this file fetches that directory of AOSP.
BINDER       := $(TOOLS)/binder-ndk
BINDER_REV   := 593e3052380a5890d9c5fcefcda1e7275f6a2c01
BINDER_URL   := https://android.googlesource.com/platform/frameworks/native/+archive/$(BINDER_REV)
BINDER_FLAGS := -I$(BINDER)/include_cpp -I$(BINDER)/include_platform
BINDER_STUB  := $(BINDER)/libbinder_ndk.so
AIDL         := $(TOOLS)/bin/aidl

$(BINDER)/libbinder_ndk.map.txt:
	mkdir -p $(BINDER).part
	curl -fsSL $(BINDER_URL)/libs/binder/ndk.tar.gz | tar -xz -C $(BINDER).part
	mv $(BINDER).part $(BINDER)

# Soong builds the "stubs" of a library in the same way: from the list of its symbols, a shared
# library with the right name and empty functions. The device has the real one.
$(BINDER_STUB): $(BINDER)/libbinder_ndk.map.txt | $(NDK)/source.properties
	sed -n 's/^ *\([A-Za-z_][A-Za-z0-9_]*\);.*/void \1(void) {}/p' $< >$(BINDER)/stub.c
	$(NCC) -w -shared -nostdlib -Wl,-soname,libbinder_ndk.so -o $@ $(BINDER)/stub.c

# The prebuilt compiler is a little newer than these headers: it passes one more table, always
# null here, to defineClass(). $(call BINDER_FIX,DIRECTORY) removes this argument.
BINDER_FIX = find $(1) -name '*.cpp' | xargs sed -i 's/, nullptr, nullptr,0)/)/'
