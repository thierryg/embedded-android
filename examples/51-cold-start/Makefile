# Makefile - the application measured here is the one of 50-perfetto.
include ../common.mk

all: bin/opaltrace.apk

bin/opaltrace.apk:
	$(MAKE) -C ../50-perfetto
	@mkdir -p bin
	cp ../50-perfetto/bin/opaltrace.apk $@
