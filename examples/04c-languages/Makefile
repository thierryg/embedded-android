# Makefile - polyglot.apk: the same function in thirteen versions. build.sh has one step for each
# language; fetch.sh downloads the small run-time libraries once.
all: bin/polyglot.apk
include ../common.mk

bin/polyglot.apk: build.sh AndroidManifest.xml $(wildcard src/org/example/polyglot/*.java lang/* glue/*) \
                  | $(NDK)/source.properties $(TOOLS)/lang/clojure
	./build.sh $(ABI)

$(TOOLS)/lang/clojure:
	ABI=$(ABI) ./fetch.sh
