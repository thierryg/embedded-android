#!/usr/bin/env python3
"""build_refcards.py - convert the reference cards of refcards/*.md to PDF.

Usage: build_refcards.py [NAME...]     build these cards (adb, fastboot...), or all of them
       build_refcards.py --list        print the names and the titles

Each card becomes refcards/NAME.pdf, A4 landscape, at most two pages. refcards/all-refcards.pdf
contains all the cards. Pipeline: Markdown -> Pandoc + refcards/card.lua, card.tex -> LuaLaTeX;
pdfunite (poppler-utils) joins the files. Only the standard library of Python is used.
Intermediate files go to book/build/refcards, or to refcards/ in the directory BOOK_BUILD.
A card that is too long, or has a line that is too wide, is an error.
"""
import argparse
import concurrent.futures
import os
import pathlib
import re
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CARDS = ROOT / 'refcards'
BUILD = pathlib.Path(os.environ.get('BOOK_BUILD', ROOT / 'book' / 'build')).resolve() / 'refcards'
ALL = 'all-refcards.pdf'
TOOLS = ('pandoc', 'lualatex', 'pdfunite')
MAX_PAGES = 2
MAX_OVERFULL = 1.0      # points
# The same sources give the same PDF: no date and no identifier of the moment.
ENVIRONMENT = {**os.environ, 'SOURCE_DATE_EPOCH': '1796083200', 'FORCE_SOURCE_DATE': '1'}


def fail(message):
    """Print an error message and stop."""
    sys.exit(f'build_refcards.py: {message}')


def run(command, **options):
    """Run a command and return its output. On failure, show the useful part of it and stop."""
    result = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                            errors='replace', env=ENVIRONMENT, **options)
    if result.returncode:
        lines = result.stdout.splitlines()
        first = next((i for i, line in enumerate(lines) if line.startswith('!')), None)
        fail(f'{" ".join(map(str, command[:2]))} failed:\n'
             + '\n'.join(lines[-20:] if first is None else lines[first:first + 10]))
    return result.stdout


def title(path):
    """Return the title in the header of a card."""
    return re.search(r'^title: *"?(.+?)"?$', path.read_text(), re.M)[1]


def names():
    """Return the names of the cards, in the order of their numbers."""
    number = re.compile(r'^number: *(\d+)$', re.M)
    paths = [path for path in CARDS.glob('*.md') if path.name != 'README.md']
    return [path.stem for path in sorted(paths, key=lambda path: int(number.search(path.read_text())[1]))]


def build(name):
    """Build one card. Two runs of LaTeX: the footer needs the number of pages."""
    source = CARDS / f'{name}.md'
    if not source.exists():
        fail(f'there is no card {name}; try --list')
    run(['pandoc', source, '--from', 'markdown-smart', '--to', 'latex', '--template', CARDS / 'card.tex',
         '--lua-filter', CARDS / 'card.lua', '-o', BUILD / f'{name}.tex'])
    for _ in range(2):
        run(['lualatex', '-interaction=nonstopmode', '-halt-on-error', f'{name}.tex'], cwd=BUILD)
    log = (BUILD / f'{name}.log').read_text(errors='replace').replace('\n', ' ')
    pages = int(re.search(r'Output written on .*?\((\d+)\s+page', log)[1])
    wide = [float(x) for x in re.findall(r'Overfull \\hbox \(([\d.]+)pt', log)]
    missing = set(re.findall(r'Missing character: There is no (.)', log))
    if pages > MAX_PAGES:
        fail(f'{name}: {pages} pages, the maximum is {MAX_PAGES}')
    if wide and max(wide) > MAX_OVERFULL:
        fail(f'{name}: a line is {max(wide)} pt too wide')
    if missing:
        fail(f'{name}: characters without a glyph: {" ".join(sorted(missing))}')
    shutil.copy(BUILD / f'{name}.pdf', CARDS / f'{name}.pdf')
    return f'refcards/{name}.pdf ({pages} page{"s" if pages > 1 else ""})'


def main():
    """Read the command line, build the cards, then the file with all of them."""
    parser = argparse.ArgumentParser(description='Convert the reference cards to PDF.')
    parser.add_argument('--list', action='store_true', help='print the names and the titles')
    parser.add_argument('name', nargs='*')
    options = parser.parse_args()
    if options.list:
        for name in names():
            print(f'{name:12} {title(CARDS / (name + ".md"))}')
        return
    absent = [tool for tool in TOOLS if not shutil.which(tool)]
    if absent:
        fail(f'missing: {", ".join(absent)}; run "make deps"')
    BUILD.mkdir(parents=True, exist_ok=True)
    with concurrent.futures.ThreadPoolExecutor(max_workers=min(4, os.cpu_count() or 1)) as pool:
        for line in pool.map(build, options.name or names()):
            print(line)
    parts = [CARDS / f'{name}.pdf' for name in names()]
    if all(part.exists() for part in parts):
        run(['pdfunite', *parts, CARDS / ALL])
        print(f'refcards/{ALL} ({len(parts)} cards)')


if __name__ == '__main__':
    main()
