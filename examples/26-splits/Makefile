# Makefile - one application, delivered as one file (bin/splits.apk) or as three (bin/split/).
APP := splits
include ../common.mk

all: bin/split/base.apk

bin/split/base.apk: bin/splits.apk split.sh
	./split.sh
