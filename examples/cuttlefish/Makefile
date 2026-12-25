# Makefile - short names for the usual commands of cvd.sh.
#
#   make fetch    download the virtual device (2.2 GB)      make start    start it
#   make status   print 1 when Android runs                 make stop     stop it
#   make check    verify the syntax of the script           make deps     install the packages

# There is nothing to compile.
all:
	@sed -n '2,/^$$/p' Makefile | sed 's/^# \{0,1\}//'

fetch start stop status:
	./cvd.sh $@

check:
	@bash -n cvd.sh && echo "cuttlefish: 1 passed, 0 failed"

deps:
	../../scripts/install-deps.sh --examples

clean:

.PHONY: all fetch start stop status check deps clean
