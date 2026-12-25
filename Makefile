# Makefile - the book, its reference cards, and its examples. "make help" lists the targets.
all: pdf refcards

pdf:
	python3 scripts/build_pdf.py

refcards:
	python3 scripts/build_refcards.py

toc:
	python3 scripts/build_pdf.py --toc

examples:
	$(MAKE) -C examples

check:
	$(MAKE) -C examples check

check-all:
	tests/run.sh --slow

check-docs:
	python3 scripts/check_docs.py

check-links:
	scripts/check_links.sh

deps:
	./scripts/install-deps.sh

clean:
	$(MAKE) -C examples clean
	rm -rf book/build

help:
	@echo "make             build embedded-android.pdf and the reference cards"
	@echo "make pdf         build only the book"
	@echo "make refcards    build only the cards, in refcards/"
	@echo "make toc         update the table of contents in README.md"
	@echo "make examples    compile the examples"
	@echo "make check       test them on an Android device (see examples/README.md)"
	@echo "make check-all   the same, with the tests that restart a second device (see tests/README.md)"
	@echo "make check-docs  report sources without documentation"
	@echo "make check-links check the addresses of the bibliography and of the useful links"
	@echo "make deps        install all packages (uses sudo)"
	@echo "make clean       remove generated files (keeps the PDFs)"

.PHONY: all pdf refcards toc examples check check-all check-docs check-links deps clean help
