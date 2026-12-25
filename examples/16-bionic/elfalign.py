#!/usr/bin/env python3
"""elfalign.py - can these ELF files run on a kernel with 16 KB pages?

Usage: elfalign.py FILE...

The loader maps each PT_LOAD segment at a multiple of its alignment (p_align). On a kernel with
pages of 16 KB, every PT_LOAD segment needs an alignment of 16384 or more. The exit status is 1
if at least one file cannot be mapped.
"""
import struct
import sys

PT_LOAD = 1


def alignments(path):
    """Return the alignments of the PT_LOAD segments, or None if the file is not ELF."""
    with open(path, 'rb') as file:
        head = file.read(64)
        if head[:4] != b'\x7fELF':
            return None
        is64 = head[4] == 2
        # e_phoff, then e_phentsize and e_phnum: at different places in ELF32 and ELF64
        if is64:
            offset, = struct.unpack_from('<Q', head, 32)
            size, count = struct.unpack_from('<HH', head, 54)
        else:
            offset, = struct.unpack_from('<I', head, 28)
            size, count = struct.unpack_from('<HH', head, 42)
        found = []
        for i in range(count):
            file.seek(offset + i * size)
            entry = file.read(size)
            if struct.unpack_from('<I', entry)[0] == PT_LOAD:
                found.append(struct.unpack_from('<Q', entry, 48)[0] if is64
                             else struct.unpack_from('<I', entry, 28)[0])
        return found


def main():
    """Print one line for each file."""
    bad = 0
    for path in sys.argv[1:]:
        found = alignments(path)
        if not found:
            print(f'{"-":>6}  {path}: not a loadable ELF file')
            continue
        ok = min(found) >= 16384
        bad += not ok
        print(f'{min(found):6}  {path}: {"16 KB pages: yes" if ok else "16 KB pages: NO"}')
    return bad > 0


if __name__ == '__main__':
    sys.exit(main())
