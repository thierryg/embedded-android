#!/usr/bin/env python3
"""zipget.py - list or extract some files of a zip archive that stays on its server.

Usage: zipget.py URL                      list: size, compressed size, name
       zipget.py URL DIRECTORY REGEX...   extract the files whose name matches one expression

The table of contents is at the end of a zip file: a few HTTP requests with a "Range" header are
enough to extract 2 MB of the 30 GB of the CTS. zipget.sh gives the same output.
"""
import os
import re
import sys
import urllib.request
import zipfile


class RemoteFile:
    """A file on a server, read in blocks of 4 MB; it has what the module zipfile needs."""

    def __init__(self, url):
        """Ask the server for the size of the file."""
        self.url, self.position, self.blocks = url, 0, {}
        with urllib.request.urlopen(urllib.request.Request(url, method="HEAD")) as answer:
            self.size = int(answer.headers["Content-Length"])

    def seekable(self):
        """Tell that seek() works."""
        return True

    def tell(self):
        """Return the position."""
        return self.position

    def seek(self, offset, origin=0):
        """Move from the start, the current position, or the end."""
        self.position = offset + (0, self.position, self.size)[origin]
        return self.position

# [snippet:remote]
    def block(self, number, length=1 << 22):
        """Return one block, from the last eight that were fetched or from the server."""
        if number not in self.blocks:
            first = number * length
            last = min(first + length, self.size) - 1
            headers = {"Range": f"bytes={first}-{last}"}
            request = urllib.request.Request(self.url, headers=headers)
            with urllib.request.urlopen(request) as answer:
                self.blocks[number] = answer.read()
            if len(self.blocks) > 8:
                del self.blocks[next(iter(self.blocks))]
        return self.blocks[number]
# [/snippet]

    def read(self, count=-1):
        """Read at the position."""
        end = self.size if count < 0 else min(self.position + count, self.size)
        data = bytearray()
        while self.position < end:
            number, start = divmod(self.position, 1 << 22)
            part = self.block(number)[start:start + end - self.position]
            data += part
            self.position += len(part)
        return bytes(data)


def extract(archive, info, directory):
    """Write one file, with its executable bit; refuse a name that leaves the directory."""
    if info.filename.startswith("/") or ".." in info.filename.split("/"):
        sys.exit(f"zipget: dangerous name {info.filename}")
    path = os.path.join(directory, info.filename)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with archive.open(info) as source, open(path, "wb") as target:
        while data := source.read(1 << 20):
            target.write(data)
    if (info.external_attr >> 16) & 0o111:
        os.chmod(path, 0o755)


def main():
    """List the archive, or extract the files that are asked for."""
    if len(sys.argv) < 2 or sys.argv[1] == "-h" or len(sys.argv) == 3:
        sys.exit(__doc__)
    archive = zipfile.ZipFile(RemoteFile(sys.argv[1]))
    for info in archive.infolist():
        if info.is_dir():
            continue
        if len(sys.argv) == 2:
            print(info.file_size, info.compress_size, info.filename)
        elif any(re.search(regex, info.filename) for regex in sys.argv[3:]):
            extract(archive, info, sys.argv[2])
            print(info.filename)


if __name__ == "__main__":
    main()
