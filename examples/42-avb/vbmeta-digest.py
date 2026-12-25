#!/usr/bin/env python3
"""vbmeta-digest.py - the digest that a bootloader gives to Android, computed from the images.

Usage: vbmeta-digest.py DIRECTORY        DIRECTORY contains vbmeta.img and the chained images

It is the SHA-256 of all the vbmeta structures, in the order of the chain. The device shows it in
ro.boot.vbmeta.digest, and Keystore certifies it (see ../42-attestation): a server can compare it
with the digests of the versions that it knows. vbmeta-digest.sh does the same.
"""
import hashlib
import os
import struct
import sys


# [snippet:digest]
def structure(path):
    """Read the vbmeta structure of an image: alone in the file, or found by the footer."""
    with open(path, 'rb') as file:
        if file.read(4) == b'AVB0':
            start = 0
        else:
            file.seek(-64, os.SEEK_END)
            magic, _, _, _, start = struct.unpack('>4sIIQQ', file.read(28))
            if magic != b'AVBf':
                sys.exit(f'vbmeta-digest: no vbmeta in {path}')
        file.seek(start)
        header = file.read(256)
        authentication, auxiliary = struct.unpack_from('>QQ', header, 12)
        return header + file.read(authentication + auxiliary)


def chained(data):
    """Names of the chain descriptors (tag 4) of a structure, in their order."""
    authentication = struct.unpack_from('>Q', data, 12)[0]
    offset, size = struct.unpack_from('>QQ', data, 96)
    at = 256 + authentication + offset
    end = at + size
    while at < end:
        tag, following = struct.unpack_from('>QQ', data, at)
        if tag == 4:
            length = struct.unpack_from('>I', data, at + 20)[0]
            yield data[at + 92:at + 92 + length].decode()
        at += 16 + following
# [/snippet]


def main():
    """Print one line for each structure, then the digest."""
    if len(sys.argv) != 2:
        sys.exit(__doc__.split('\n\n')[1])
    total = hashlib.sha256()
    names = ['vbmeta']
    for name in names:
        data = structure(os.path.join(sys.argv[1], name + '.img'))
        total.update(data)
        names += chained(data)
        print(f'{len(data):6} {name}')
    print(total.hexdigest())


main()
