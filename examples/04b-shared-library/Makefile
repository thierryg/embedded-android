# Makefile - one library, eight applications. build.sh shows every step; "make check" starts a
# second virtual device for the part that changes /system (about two minutes);
# "make check-first" runs only the tests of the first device.
include ../common.mk

all: bin/app-dynamic.apk
bin/app-dynamic.apk: build.sh $(shell find library ui apk aidl service app system -type f) | $(NDK)/source.properties
	./build.sh

check-first: all
	@./test.sh --first
.PHONY: check-first
