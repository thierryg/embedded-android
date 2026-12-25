# Makefile - the parsers need no compilation; make-samples.sh builds the packages that they read.
include ../common.mk

all: bin/sample.apk
bin/sample.apk: make-samples.sh $(shell find sample -type f) | $(NDK)/source.properties
	./make-samples.sh

# The App Bundle needs bundletool, which bundle.sh downloads (32 MB).
bin/sample.aab: bundle.sh bin/sample.apk $(shell find extra -type f)
	./bundle.sh
check-bundle: bin/sample.aab
	@./test-bundle.sh
.PHONY: check-bundle
