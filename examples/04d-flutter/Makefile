# Makefile - cross.apk, a Flutter application built without the Flutter tool, and baseline.apk,
# the same screen with views and in a WebView. fetch.sh downloads the parts of Flutter once.
#
#   make measure   compare the start, the memory and the size of the three screens (3 minutes)
all: bin/cross.apk
include ../common.mk

bin/cross.apk: build.sh AndroidManifest.xml $(wildcard lib/* src/org/example/cross/*) \
               $(shell find baseline -type f) | $(NDK)/source.properties $(TOOLS)/flutter/engine/libflutter.so
	./build.sh

$(TOOLS)/flutter/engine/libflutter.so:
	./fetch.sh

measure: all
	./measure.sh
