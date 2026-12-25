#!/usr/bin/env python3
"""dexread.py - read the tables of a DEX file, without any library.

Usage: dexread.py [-f] [-l] [-s] [-m] [-c] FILE     (default: -f)
  -f  header of each DEX, with the checksum and the signature computed again
  -l  map list: all the sections of the file         -s  strings
  -m  methods referred to by the file                -c  classes and methods that it defines
FILE is a .dex, or a .jar or .apk (its classes.dex is read). Since version 041, one file is a
container of several DEX, which share their data: every offset counts from its start.
"""
import hashlib
import struct
import sys
import zipfile
import zlib

HEADER = ('file_size header_size endian_tag link_size link_off map_off string_ids_size '
          'string_ids_off type_ids_size type_ids_off proto_ids_size proto_ids_off '
          'field_ids_size field_ids_off method_ids_size method_ids_off class_defs_size '
          'class_defs_off data_size data_off').split()
ITEMS = {0: 'header', 1: 'string_id', 2: 'type_id', 3: 'proto_id', 4: 'field_id', 5: 'method_id',
         6: 'class_def', 7: 'call_site_id', 8: 'method_handle', 0x1000: 'map_list',
         0x1001: 'type_list', 0x1002: 'annotation_set_ref_list', 0x1003: 'annotation_set',
         0x2000: 'class_data', 0x2001: 'code', 0x2002: 'string_data', 0x2003: 'debug_info',
         0x2004: 'annotation', 0x2005: 'encoded_array', 0x2006: 'annotations_directory',
         0xf000: 'hiddenapi_class_data'}


class Dex:
    """One logical DEX: the header at offset BASE of the bytes DATA of the file."""

    def __init__(self, data, base):
        self.data, self.base = data, base
        self.version = data[base + 4:base + 7].decode()
        self.checksum = self.u4(base + 8)
        self.signature = data[base + 12:base + 32]
        for i, name in enumerate(HEADER):
            setattr(self, name, self.u4(base + 32 + 4 * i))

    # [snippet:access]
    def u2(self, offset):
        """Read an unsigned number of 16 bits, little-endian."""
        return struct.unpack_from('<H', self.data, offset)[0]

    def u4(self, offset):
        """Read an unsigned number of 32 bits, little-endian."""
        return struct.unpack_from('<I', self.data, offset)[0]

    def uleb(self, offset):
        """Read a ULEB128: 7 bits per byte, the high bit says that another byte follows."""
        value = shift = 0
        while True:
            byte = self.data[offset]
            value |= (byte & 0x7f) << shift
            shift, offset = shift + 7, offset + 1
            if byte < 0x80:
                return value, offset

    def string(self, index):
        """string_id -> offset -> length in UTF-16 units, then MUTF-8 with a final zero."""
        _, start = self.uleb(self.u4(self.string_ids_off + 4 * index))
        return self.data[start:self.data.index(0, start)].decode('utf-8', 'replace')

    def type(self, index):
        """type_id -> string: a descriptor such as I, [J or Ljava/lang/String;"""
        return self.string(self.u4(self.type_ids_off + 4 * index))

    def method(self, index):
        """method_id -> class, prototype, name: (class, name, signature)."""
        offset = self.method_ids_off + 8 * index
        proto = self.proto_ids_off + 12 * self.u2(offset + 2)
        params, args = self.u4(proto + 8), ''
        if params:
            args = ''.join(self.type(self.u2(params + 4 + 2 * i)) for i in range(self.u4(params)))
        return (self.type(self.u2(offset)), self.string(self.u4(offset + 4)),
                f'({args}){self.type(self.u4(proto + 4))}')
    # [/snippet]

    def show_header(self):
        """Print the header, and check the two sums that it contains."""
        end = self.base + self.file_size
        adler = zlib.adler32(self.data[self.base + 12:end])
        sha1 = hashlib.sha1(self.data[self.base + 32:end]).digest()
        print(f'version          {self.version}')
        print(f'checksum         {self.checksum:08x} ({"ok" if adler == self.checksum else "BAD"})')
        print(f'signature        {self.signature.hex()} ({"ok" if sha1 == self.signature else "BAD"})')
        for name in HEADER:
            if not name.endswith('_off') and name not in ('endian_tag', 'link_size'):
                print(f'{name:<16} {getattr(self, name)}')

    def show_map(self):
        """Print the list of the sections: type, number of items, offset."""
        for i in range(self.u4(self.map_off)):
            item = self.map_off + 4 + 12 * i
            kind = self.u2(item)
            print(f'{ITEMS.get(kind, hex(kind)):<24} {self.u4(item + 4):7} at 0x{self.u4(item + 8):06x}')

    def show_classes(self):
        """Print each class_def with the methods of its class_data (all numbers are ULEB128)."""
        for i in range(self.class_defs_size):
            offset = self.class_defs_off + 32 * i
            print(f'class {self.type(self.u4(offset))}')
            pos = self.u4(offset + 24)
            if not pos:             # an interface without code or a marker
                continue
            counts = []
            for _ in range(4):      # static fields, instance fields, direct and virtual methods
                value, pos = self.uleb(pos)
                counts.append(value)
            for _ in range(counts[0] + counts[1]):
                _, pos = self.uleb(pos)
                _, pos = self.uleb(pos)
            for number in counts[2:]:
                index = 0           # each index is the difference with the previous one
                for _ in range(number):
                    delta, pos = self.uleb(pos)
                    _, pos = self.uleb(pos)
                    code, pos = self.uleb(pos)
                    index += delta
                    _, name, signature = self.method(index)
                    size = (f'{self.u2(code)} registers, {self.u4(code + 12)} code units' if code
                            else 'no code')
                    print(f'  {name}{signature}: {size}')


def read(path):
    """Return the bytes of a DEX file, or of classes.dex in a ZIP archive."""
    if zipfile.is_zipfile(path):
        with zipfile.ZipFile(path) as archive:
            return archive.read('classes.dex')
    with open(path, 'rb') as file:
        return file.read()


def main():
    options = ''.join(a[1:] for a in sys.argv[1:] if a.startswith('-')) or 'f'
    paths = [a for a in sys.argv[1:] if not a.startswith('-')]
    if len(paths) != 1 or set(options) - set('flsmc'):
        sys.exit(__doc__)
    data, base = read(paths[0]), 0
    # [snippet:container]
    while base < len(data):
        if data[base:base + 4] != b'dex\n':
            sys.exit(f'dexread: no DEX at offset {base}')
        dex = Dex(data, base)
        print(f'== DEX at offset {base}')
        if 'f' in options:
            dex.show_header()
        if 'l' in options:
            dex.show_map()
        if 's' in options:
            for i in range(dex.string_ids_size):
                print(f'{i:5} {dex.string(i)}')
        if 'm' in options:
            for i in range(dex.method_ids_size):
                print('{:5} {}.{}{}'.format(i, *dex.method(i)))
        if 'c' in options:
            dex.show_classes()
        base += dex.file_size       # version 041: the next logical DEX, else the end
    # [/snippet]


if __name__ == '__main__':
    main()
