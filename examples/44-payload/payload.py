#!/usr/bin/env python3
"""payload.py - read, check and apply the payload of an A/B update, without any library.

Usage: payload.py info  FILE                       header, manifest, partitions, operations
       payload.py ops   FILE PARTITION             the operations of one partition
       payload.py apply FILE PARTITION NEW [OLD]   rebuild a partition image, as update_engine does
       payload.py diff  OLD NEW                    classify the blocks of NEW, as delta_generator does

FILE is a payload.bin, or the OTA package (.zip) that contains it. The layout and the numbers of
the fields come from system/update_engine/update_metadata.proto. The binary patches (BSDIFF,
PUFFDIFF, ZUCCHINI, LZ4DIFF) are listed but not applied. payload.sh does the same in bash.
"""
import bz2
import collections
import hashlib
import lzma
import struct
import sys

BLOCK = 4096
OPERATIONS = ['REPLACE', 'REPLACE_BZ', 'MOVE', 'BSDIFF', 'SOURCE_COPY', 'SOURCE_BSDIFF', 'ZERO',
              'DISCARD', 'REPLACE_XZ', 'PUFFDIFF', 'BROTLI_BSDIFF', 'ZUCCHINI', 'LZ4DIFF_BSDIFF',
              'LZ4DIFF_PUFFDIFF', 'REPLACE_ZSTD']


def fail(message):
    """Print a message and stop."""
    sys.exit(f'payload: {message}')


# [snippet:protobuf]
def varint(data, at):
    """Decode one variable-length integer: 7 bits per byte, the lowest first."""
    value = shift = 0
    while True:
        byte = data[at]
        value |= (byte & 0x7f) << shift
        at, shift = at + 1, shift + 7
        if byte < 0x80:
            return value, at


def message(data):
    """Decode one level of a protobuf message: {field number: [values]}."""
    fields, at = collections.defaultdict(list), 0
    while at < len(data):
        key, at = varint(data, at)
        kind = key & 7
        if kind == 0:                       # integer
            value, at = varint(data, at)
        elif kind == 2:                     # string, bytes, or message: a length, then the bytes
            size, at = varint(data, at)
            value, at = data[at:at + size], at + size
        else:                               # fixed 64 bits (1) or 32 bits (5)
            size = 8 if kind == 1 else 4
            value, at = int.from_bytes(data[at:at + size], 'little'), at + size
        fields[key >> 3].append(value)
    return fields
# [/snippet]


def number(fields, tag, default=0):
    """Return an integer field, or its default value."""
    return fields[tag][-1] if fields[tag] else default


def text(fields, tag):
    """Return a string field."""
    return fields[tag][-1].decode() if fields[tag] else ''


def extents(operation, tag):
    """Return the extents of an operation: [(first block, number of blocks)]."""
    return [(number(e, 1), number(e, 2)) for e in map(message, operation[tag])]


def blocks(list_of_extents):
    """Count the blocks of a list of extents."""
    return sum(count for _, count in list_of_extents)


class Payload:
    """An open payload: its header, its manifest, and access to its data."""

    # [snippet:header]
    def __init__(self, path):
        self.file = open(path, 'rb')
        self.start = 0
        if self.file.read(4) == b'PK\x03\x04':
            self.start = self.find_in_zip()
        self.file.seek(self.start)
        magic, self.version, size, self.signature_size = struct.unpack('>4sQQI', self.file.read(24))
        if magic != b'CrAU':
            fail(f'{path}: not a payload')
        self.manifest_size = size
        self.manifest = message(self.file.read(size))
        self.data = self.start + 24 + size + self.signature_size
    # [/snippet]

    def find_in_zip(self):
        """Return the offset of payload.bin: it is stored without compression, to be streamed."""
        at = 0
        while True:
            self.file.seek(at)
            head = self.file.read(30)
            if head[:4] != b'PK\x03\x04':
                fail('no payload.bin in this archive')
            size, name_size, extra_size = struct.unpack('<IxxxxHH', head[18:30])
            name = self.file.read(name_size)
            at += 30 + name_size + extra_size
            if name == b'payload.bin':
                return at
            at += size

    def partitions(self):
        """Return the decoded PartitionUpdate messages."""
        return [message(p) for p in self.manifest[13]]

    def partition(self, name):
        """Return one PartitionUpdate message."""
        for p in self.partitions():
            if text(p, 1) == name:
                return p
        fail(f'no partition {name}')

    def blob(self, operation):
        """Return the data of an operation, after the check of its hash."""
        self.file.seek(self.data + number(operation, 2))
        data = self.file.read(number(operation, 3))
        if operation[8] and hashlib.sha256(data).digest() != operation[8][-1]:
            return None
        return data


def info(path):
    """Command info."""
    payload = Payload(path)
    m = payload.manifest
    kind = 'full' if number(m, 12) == 0 else 'incremental' if any(
        message(p)[6] for p in m[13]) else 'partial, full images'
    print(f'format           CrAU version {payload.version}, manifest {payload.manifest_size} bytes, '
          f'signature {payload.signature_size} bytes')
    print(f'type             {kind} (minor version {number(m, 12)})')
    print(f'partial update   {"yes" if number(m, 16) else "no"}')
    print(f'max timestamp    {number(m, 14)}')
    print(f'security patch   {text(m, 18) or "none"}')
    if m[15]:
        d = message(m[15][-1])
        print(f'snapshots        {"yes" if number(d, 2) else "no"}, '
              f'compression {(text(d, 4) or "default") if number(d, 3) else "no"}, '
              f'COW version {number(d, 5)}, compressed by {number(d, 7)} bytes')
        for group in map(message, d[1]):
            print(f'group            {text(group, 1)}, {number(group, 2)} bytes')
    print(f'\n{"partition":<20}{"size":>12}{"operations":>12}{"data":>12}{"COW":>12}  source')
    count, written, size = collections.Counter(), collections.Counter(), collections.Counter()
    for p in payload.partitions():
        data = 0
        for operation in map(message, p[8]):
            name = OPERATIONS[number(operation, 1)]
            count[name] += 1
            written[name] += blocks(extents(operation, 6))
            size[name] += number(operation, 3)
            data += number(operation, 3)
        old = message(p[6][-1])[2][-1].hex()[:16] if p[6] else '-'
        print(f'{text(p, 1):<20}{number(message(p[7][-1]), 1):>12}{len(p[8]):>12}{data:>12}'
              f'{number(p, 19):>12}  {old}')
    print(f'\n{"operation":<20}{"count":>12}{"blocks":>12}{"data":>12}')
    for name in OPERATIONS:
        if count[name]:
            print(f'{name:<20}{count[name]:>12}{written[name]:>12}{size[name]:>12}')


def ops(path, name):
    """Command ops."""
    for i, operation in enumerate(map(message, Payload(path).partition(name)[8])):
        def show(tag):
            return ' '.join(f'{first}+{count}' for first, count in extents(operation, tag)) or '-'
        print(f'{i:<5}{OPERATIONS[number(operation, 1)]:<16}{number(operation, 3):>8}  '
              f'to {show(6)}  from {show(4)}')


# [snippet:apply]
def apply(path, name, new_path, old_path=None):
    """Command apply: execute the operations in order, with the same checks as update_engine."""
    payload = Payload(path)
    partition = payload.partition(name)
    old = open(old_path, 'rb') if old_path else None
    target = message(partition[7][-1])
    with open(new_path, 'w+b') as new:
        new.truncate(number(target, 1))
        for i, operation in enumerate(map(message, partition[8])):
            kind = OPERATIONS[number(operation, 1)]
            data = payload.blob(operation)
            if data is None:
                fail(f'operation {i} ({kind}): the hash of the data is wrong')
            if kind == 'REPLACE_XZ':
                data = lzma.decompress(data)
            elif kind == 'REPLACE_BZ':
                data = bz2.decompress(data)
            elif kind == 'ZERO':
                data = bytes(blocks(extents(operation, 6)) * BLOCK)
            elif kind == 'SOURCE_COPY':
                if not old:
                    fail(f'operation {i} ({kind}): an incremental payload needs the old image')
                data = b''
                for first, count in extents(operation, 4):
                    old.seek(first * BLOCK)
                    data += old.read(count * BLOCK)
                if operation[9] and hashlib.sha256(data).digest() != operation[9][-1]:
                    fail(f'operation {i} ({kind}): wrong source, '
                         'this payload was made for another build')
            elif kind != 'REPLACE':
                fail(f'operation {i}: {kind} is not implemented here')
            for first, count in extents(operation, 6):
                new.seek(first * BLOCK)
                new.write(data[:count * BLOCK])
                data = data[count * BLOCK:]
        new.seek(0)
        digest = hashlib.sha256(new.read()).digest()
    if digest != target[2][-1]:
        fail('the hash of the new partition is wrong')
    print(f'{name}: {len(partition[8])} operations, sha256 {digest.hex()}')
# [/snippet]


# [snippet:diff]
def diff(old_path, new_path):
    """Command diff: the first pass of delta_generator, block by block."""
    where = {}
    with open(old_path, 'rb') as old:
        for number_of_block, data in enumerate(iter(lambda: old.read(BLOCK), b'')):
            where.setdefault(hashlib.sha256(data).digest(), number_of_block)
    zero = hashlib.sha256(bytes(BLOCK)).digest()
    count = collections.Counter()
    with open(new_path, 'rb') as new:
        for number_of_block, data in enumerate(iter(lambda: new.read(BLOCK), b'')):
            digest = hashlib.sha256(data).digest()
            if digest == zero:
                count['zero'] += 1
            elif digest in where:
                count['same place' if where[digest] == number_of_block else 'moved'] += 1
            else:
                count['new'] += 1
    for name, operation in (('same place', 'SOURCE_COPY'), ('moved', 'SOURCE_COPY'),
                            ('zero', 'ZERO'), ('new', 'REPLACE or a patch')):
        print(f'{name:<12}{count[name]:>8} blocks{count[name] * BLOCK:>12} bytes  {operation}')
# [/snippet]


COMMANDS = {'info': (info, 1, 1), 'ops': (ops, 2, 2), 'apply': (apply, 3, 4), 'diff': (diff, 2, 2)}
if __name__ == '__main__':
    command, least, most = COMMANDS.get(sys.argv[1] if len(sys.argv) > 1 else '', (None, 0, 0))
    if not command or not least <= len(sys.argv) - 2 <= most:
        sys.exit(__doc__)
    command(*sys.argv[2:])
