# Makefile - the parsers need no compilation; their subject is the package of ../04-app.
include ../common.mk

all: bin/journal.apk
bin/journal.apk:
	$(MAKE) -C ../04-app
	@mkdir -p bin
	cp ../04-app/bin/journal.apk $@
