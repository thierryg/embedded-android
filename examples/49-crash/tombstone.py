#!/usr/bin/env python3
"""tombstone.py - the useful lines of a tombstone, with functions and line numbers.

Usage: tombstone.py [-n FRAMES] TOMBSTONE [DIRECTORY...]

The directories contain the unstripped programs and libraries: for a platform build,
out/target/product/NAME/symbols; for the NDK, app/build/intermediates/cxx or your own directory.
A file is recognized by its build identifier, not by its name; when the tombstone has none, because
crash_dump could not read the program, the frame stays without a function. LLVM_BIN gives the directory of
llvm-symbolizer and llvm-readelf (default: from PATH).
"""
import argparse
import os
import pathlib
import re
import subprocess

FRAME = re.compile(r'#(\d+) pc ([0-9a-f]+)  (\S+)(?: \((?!BuildId)(.*?)\))?(?: \(BuildId: ([0-9a-f]+)\))?$')


def tool(name):
    """Path of an LLVM tool."""
    return os.path.join(os.environ.get('LLVM_BIN', ''), name)


# [snippet:symbols]
def index(directories):
    """Return {build identifier: file} for the ELF files of the directories."""
    found = {}
    for directory in directories:
        for path in sorted(pathlib.Path(directory).rglob('*')):
            if path.is_file() and path.open('rb').read(4) == b'\x7fELF':
                notes = subprocess.run([tool('llvm-readelf'), '-n', path], capture_output=True, text=True)
                match = re.search(r'Build ID: ([0-9a-f]+)', notes.stdout)
                if match:
                    found.setdefault(match[1], path)
    return found


def symbolize(path, address):
    """Return ['function at file:line', ...]: several entries when functions were inlined."""
    answer = subprocess.run([tool('llvm-symbolizer'), '--obj', path, '--functions=short', '--basenames',
                             '0x' + address], capture_output=True, text=True).stdout.splitlines()
    lines = [line for line in answer if line]
    return [f'{name} at {place.rsplit(":", 1)[0]}' for name, place in zip(lines[::2], lines[1::2])]
# [/snippet]


def main():
    """Print the header, then the first backtrace, the one of the thread that crashed."""
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('-n', type=int, default=8, metavar='FRAMES')
    parser.add_argument('tombstone')
    parser.add_argument('directories', nargs='*', metavar='DIRECTORY')
    options = parser.parse_args()
    files = index(options.directories)
    frames = 0
    with open(options.tombstone, encoding='utf-8', errors='replace') as tombstone:
        for line in tombstone:
            line = line.strip()
            if re.match(r'(Cmdline|Abort message|Cause|signal)\b', line):
                print(line)
            match = FRAME.search(line)
            if match and frames < options.n:
                number, address, path, function, build = match.groups()
                known = symbolize(files[build], address) if build in files else []
                for text in known or [f'{function or "?"} ({os.path.basename(path)})']:
                    print(f'  #{number} {text}')
                frames += 1
            elif frames and not match:
                break                                   # end of the first backtrace


if __name__ == '__main__':
    main()
