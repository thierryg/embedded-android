# Makefile - build or test all the examples.
DIRS := $(sort $(dir $(wildcard [0-9][0-9]*/Makefile)))

all:
	@for d in $(DIRS); do $(MAKE) -s -C $$d || exit 1; done

check:
	@failed=; for d in $(DIRS); do $(MAKE) -s -C $$d check || failed="$$failed $$d"; done; \
	[ -z "$$failed" ] || { echo "FAILED:$$failed"; exit 1; }; echo "All tests passed."

clean:
	@for d in $(DIRS); do $(MAKE) -s -C $$d clean; done

.PHONY: all check clean
