#!/usr/bin/env python3
"""artfile.py FILE... - tell what a file of ART is, and print its header.

  .dex            magic, version, sizes; every DEX of a container (see dexread.py for the tables)
  .vdex           sections and checksums of the DEX files
  .odex, .oat     ELF file whose .rodata section begins with an OAT header; its key-value store
  .art            image of a heap: addresses, boot image that it depends on
  .prof           profile: sections and DEX files that it describes

No library: only the layouts of runtime/vdex_file.h, runtime/oat/oat.h, runtime/oat/image.h and
libprofile/profile/profile_compilation_info.cc of ART. Same output as artfile.sh.
"""
import os
import struct
import sys

VDEX_SECTIONS = ["checksums", "dex files", "verifier deps", "type lookup tables"]
PROFILE_SECTIONS = ["dex files", "extra descriptors", "classes", "methods", "aggregation counts",
                    "classes no preload", "processes", "process startup classes"]
IMAGE_TYPES = ["boot image", "boot image extension", "app image", "runtime image"]
ISAS = ["none", "arm", "arm64", "thumb2", "riscv64", "x86", "x86_64"]
# Keys of the OAT header whose values are printed; the others are long lists of files.
KEYS = ("compilation-reason", "compiler-filter", "concurrent-copying", "debuggable")


def u2(data, offset):
    """Read an unsigned number of 16 bits, little-endian."""
    return struct.unpack_from("<H", data, offset)[0]


def u4(data, offset):
    """Read an unsigned number of 32 bits, little-endian."""
    return struct.unpack_from("<I", data, offset)[0]


def u8(data, offset):
    """Read an unsigned number of 64 bits, little-endian."""
    return struct.unpack_from("<Q", data, offset)[0]


def text(data, offset):
    """Read a string that ends with a zero."""
    return data[offset:data.index(b"\0", offset)].decode()


def dex(data):
    """One line per DEX: since version 041 a file can contain several."""
    offset = 0
    while offset < len(data) and data[offset:offset + 4] == b"dex\n":
        size = u4(data, offset + 32)
        print(f"  dex {text(data, offset + 4)} at {offset}: {size} bytes, "
              f"checksum {u4(data, offset + 8):08x}, {u4(data, offset + 96)} classes, "
              f"{u4(data, offset + 88)} methods")
        offset += size


def vdex(data):
    """Magic, version, number of sections, then (kind, offset, size) for each section."""
    print(f"  vdex {text(data, 4)}")
    for i in range(u4(data, 8)):
        kind, offset, size = struct.unpack_from("<III", data, 12 + 12 * i)
        print(f"  {VDEX_SECTIONS[kind]}: {size} bytes at {offset}")
        if kind == 0:
            sums = [f"{u4(data, offset + 4 * n):08x}" for n in range(size // 4)]
            print("    " + " ".join(sums))


def oat(data):
    """Find .rodata in the section headers of the ELF file: the OAT header is its beginning."""
    table, entry, count, names = u8(data, 40), u2(data, 58), u2(data, 60), u2(data, 62)
    strings = u8(data, table + entry * names + 24)
    for i in range(count):
        section = table + entry * i
        name = text(data, strings + u4(data, section))
        if name in (".rodata", ".text", ".gnu_debugdata"):
            print(f"  section {name}: {u8(data, section + 32)} bytes")
        if name == ".rodata":
            base = u8(data, section + 24)
    if data[base:base + 4] != b"oat\n":
        print("  no OAT header")
        return
    print(f"  oat {text(data, base + 4)} for {ISAS[u4(data, base + 12)]}, "
          f"checksum {u4(data, base + 8):08x}, {u4(data, base + 20)} dex files")
    # The key-value store: pairs of strings, each with a final zero, up to its size.
    position, end = base + 76, base + 76 + u4(data, base + 72)
    while position < end:
        key = text(data, position)
        position += len(key) + 1
        value = text(data, position)
        position += len(value) + 1
        if key in ("apex-versions", "dex2oat-cmdline"):  # padded with zeros to a fixed length
            while position < end and data[position] == 0:
                position += 1
        if key in KEYS:
            print(f"  {key} = {value}")


def art(data):
    """The fields of GlobalImageHeader."""
    print(f"  art {text(data, 4)}: {IMAGE_TYPES[u4(data, 68)]}, {u4(data, 12)} component(s)")
    print(f"  address {u4(data, 16):08x}, {u4(data, 8)} bytes reserved, "
          f"checksum {u4(data, 20):08x}, checksum of the oat {u4(data, 24):08x}")
    if u4(data, 48):
        print(f"  needs the boot image {u4(data, 44):08x}-{u4(data, 44) + u4(data, 48):08x}, "
              f"checksum {u4(data, 56):08x}")


def prof(data):
    """Magic, version, number of sections; the section of the DEX files is not compressed."""
    kind = {"016": "boot image", "015": "application"}.get(text(data, 4), "unknown")
    print(f"  profile {text(data, 4)} ({kind})")
    for i in range(u4(data, 8)):
        section, offset, size, inflated = struct.unpack_from("<IIII", data, 12 + 16 * i)
        print(f"  {PROFILE_SECTIONS[section]}: {size} bytes" +
              (f", {inflated} inflated" if inflated else ""))
        if section == 0:
            position = offset + 2
            for _ in range(u2(data, offset)):
                size = u2(data, position + 12)
                name = data[position + 14:position + 14 + size].decode()
                print(f"    {name}: checksum {u4(data, position):08x}, "
                      f"{u4(data, position + 4)} types, {u4(data, position + 8)} methods")
                position += 14 + size


READERS = {b"dex\n": ("DEX", dex), b"vdex": ("VDEX", vdex), b"\x7fELF": ("ELF", oat),
           b"art\n": ("ART image", art), b"pro\0": ("ART profile", prof)}


def main(paths):
    """Choose the reader from the first four bytes of each file."""
    if not paths:
        sys.exit(__doc__)
    for path in paths:
        with open(path, "rb") as f:
            data = f.read()
        name, reader = READERS.get(data[:4], ("unknown", None))
        print(f"{os.path.basename(path)}: {name}, {len(data)} bytes")
        if reader:
            reader(data)


if __name__ == "__main__":
    main(sys.argv[1:])
