#!/usr/bin/env python3
"""kmi.py - compare the symbols that kernel modules need with those that a kernel offers.

Usage: kmi.py [-v] MODULE.SYMVERS MODULE.ko...
       -v   print every symbol, not only the problems

A module carries, in its section __versions, the checksum (CRC) of each symbol that it
imports, as it was when the module was compiled. The kernel compares them when it loads the
module; this program does the same comparison before. The exit status is 1 if a module
cannot load.
"""
import struct
import sys


# [snippet:elf]
def sections(data):
    """Return {name: (offset, size)} of an ELF64 little-endian object file."""
    assert data[:6] == b'\x7fELF\x02\x01', 'not a 64-bit little-endian ELF file'
    table, = struct.unpack_from('<Q', data, 40)
    entry, count, names = struct.unpack_from('<HHH', data, 58)
    rows = [struct.unpack_from('<IIQQQQIIQQ', data, table + i * entry) for i in range(count)]
    base = rows[names][4]
    return {data[base + r[0]:data.index(0, base + r[0])].decode(): (r[4], r[5]) for r in rows}


def imports(data):
    """Return {symbol: crc}: entries of 64 bytes, a CRC in 8 bytes, then the name."""
    offset, size = sections(data)['__versions']
    result = {}
    for at in range(offset, offset + size, 64):
        crc, name = struct.unpack_from('<Q56s', data, at)
        result[name.split(b'\0')[0].decode()] = crc
    return result
# [/snippet]


def vermagic(data):
    """Return the version string that the kernel compares first."""
    offset, size = sections(data)['.modinfo']
    for item in data[offset:offset + size].split(b'\0'):
        if item.startswith(b'vermagic='):
            return item[9:].decode().strip()
    return '?'


def main():
    """Check each module against the table of the kernel."""
    arguments = sys.argv[1:]
    verbose = arguments[:1] == ['-v']
    arguments = arguments[verbose:]
    if len(arguments) < 2:
        sys.exit(__doc__)
    kernel = {}
    for line in open(arguments[0]):
        crc, symbol, provider = line.split('\t')[:3]
        kernel[symbol] = (int(crc, 16), provider)
    bad = False
    for path in arguments[1:]:
        data = open(path, 'rb').read()
        counts = {'ok': 0, 'CHANGED': 0, 'MISSING': 0}
        lines = []
        for symbol, crc in sorted(imports(data).items()):
            have, provider = kernel.get(symbol, (None, '-'))
            state = 'MISSING' if have is None else 'ok' if have == crc else 'CHANGED'
            counts[state] += 1
            if verbose or state != 'ok':
                lines.append(f'  {state:<8}{crc:08x}  {symbol}  {provider}')
        print(f'{path.rsplit("/", 1)[-1]}: ' + ', '.join(f'{n} {k}' for k, n in counts.items())
              + f'  [{vermagic(data)}]')
        print(*lines, sep='\n', end='\n' if lines else '')
        bad |= counts['ok'] != sum(counts.values())
    return bad


if __name__ == '__main__':
    sys.exit(main())
