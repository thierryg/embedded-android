#!/usr/bin/env python3
"""classpath.py - read or extend a class path fragment of Android (/system/etc/classpaths/*.pb).

Usage: classpath.py FILE                    print the jars, one per line
       classpath.py FILE CLASSPATH PATH     print the fragment with one more jar, on stdout

At boot, derive_classpath merges these files into the variables BOOTCLASSPATH (CLASSPATH is 1
in the file) and SYSTEMSERVERCLASSPATH (2). The format is a protocol buffer, defined in
packages/modules/common/proto/classpaths.proto: a list of messages {path = 1; classpath = 2}.
"""
import sys

NAMES = {1: 'BOOTCLASSPATH', 2: 'SYSTEMSERVERCLASSPATH', 3: 'DEX2OATBOOTCLASSPATH',
         4: 'STANDALONE_SYSTEMSERVER_JARS'}


def varint(data, pos):
    """Decode a variable length integer; return it with the position that follows."""
    value = shift = 0
    while True:
        byte = data[pos]
        pos += 1
        value |= (byte & 0x7f) << shift
        shift += 7
        if not byte & 0x80:
            return value, pos


def fields(data):
    """Yield (number, value) for each field of a message; a value is an int or bytes."""
    pos = 0
    while pos < len(data):
        tag, pos = varint(data, pos)
        value, pos = varint(data, pos)
        if tag & 7 == 2:                            # length-delimited: string or message
            value, pos = data[pos:pos + value], pos + value
        yield tag >> 3, value


def encode(value):
    """Encode an integer as a varint."""
    out = bytearray()
    while value > 0x7f:
        out.append(value & 0x7f | 0x80)
        value >>= 7
    out.append(value)
    return bytes(out)


def jar(path, classpath):
    """Encode one entry of the list."""
    body = b'\x0a' + encode(len(path)) + path + b'\x10' + encode(classpath)
    return b'\x0a' + encode(len(body)) + body


def main():
    """Print the content of the file, or a copy with one more entry."""
    if len(sys.argv) not in (2, 4):
        sys.exit('usage: classpath.py FILE [CLASSPATH PATH]')
    with open(sys.argv[1], 'rb') as f:
        data = f.read()
    if len(sys.argv) == 4:
        sys.stdout.buffer.write(data + jar(sys.argv[3].encode(), int(sys.argv[2])))
        return
    for _, message in fields(data):
        entry = dict(fields(message))
        print(NAMES.get(entry.get(2), 'UNKNOWN'), entry[1].decode())


main()
