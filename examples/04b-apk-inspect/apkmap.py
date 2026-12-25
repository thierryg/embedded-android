#!/usr/bin/env python3
"""apkmap.py - what ../04-apk leaves out of an APK: the map of the file, the signing block, resources.

Usage: apkmap.py layout FILE          every byte of the archive in order, and the alignments
       apkmap.py block FILE           all the pairs of the APK signing block, all the signers
       apkmap.py xml FILE ENTRY       a binary XML file, chunk by chunk
       apkmap.py table FILE           resources.arsc: pools, packages, types, configurations
       apkmap.py values FILE [ID]     the resources, or one of them (0x7f010000), with the offsets
       apkmap.py idsig FILE           FILE.idsig, the signature v4, and its hash tree computed again

Nothing is taken for granted: the numbers come from the file. The structures are those of
frameworks/base/libs/androidfw/include/androidfw/ResourceTypes.h and of tools/apksig.
"""
import hashlib
import struct
import sys
import zlib

SCHEMES = {
    0x7109871a: "scheme v2", 0xf05368c0: "scheme v3", 0x1b93ad61: "scheme v3.1",
    0x70e1c89f: "scheme v3.2", 0x6dff800d: "source stamp v2", 0x2b09189e: "source stamp v1",
    0x42726577: "padding", 0x504b4453: "dependencies, encrypted for the store",
}
ALGORITHMS = {
    0x0101: "RSA-PSS SHA-256", 0x0102: "RSA-PSS SHA-512", 0x0103: "RSA SHA-256",
    0x0104: "RSA SHA-512", 0x0201: "ECDSA SHA-256", 0x0202: "ECDSA SHA-512", 0x0301: "DSA SHA-256",
    0x0421: "RSA verity", 0x0423: "ECDSA verity", 0x0425: "DSA verity", 0x0501: "ML-DSA",
}
CAPABILITIES = ["installed data", "shared UID", "permission", "rollback", "auth"]
NONE = 0xffffffff


def u16(data, at):
    """An unsigned number of 16 bits, little-endian."""
    return struct.unpack_from("<H", data, at)[0]


def u32(data, at):
    """An unsigned number of 32 bits, little-endian."""
    return struct.unpack_from("<I", data, at)[0]


def u64(data, at):
    """An unsigned number of 64 bits, little-endian."""
    return struct.unpack_from("<Q", data, at)[0]


def sha(part):
    """SHA-256, in hexadecimal."""
    return hashlib.sha256(part).hexdigest()


# ---- the archive

def directory(data):
    """Return (start of the central directory, start of its end record)."""
    end = data.rfind(b"PK\5\6")
    return u32(data, end + 16), end


def entries(data):
    """Return a list of (local header, data, packed size, real size, method, flags, name), sorted."""
    at, end = directory(data)
    found = []
    while data[at:at + 4] == b"PK\1\2":
        local, length = u32(data, at + 42), u16(data, at + 28)
        start = local + 30 + u16(data, local + 26) + u16(data, local + 28)
        found.append((local, start, u32(data, at + 20), u32(data, at + 24), u16(data, at + 10),
                      u16(data, at + 8), data[at + 46:at + 46 + length].decode()))
        at += 46 + length + u16(data, at + 30) + u16(data, at + 32)
    return sorted(found)


def content(data, name):
    """The bytes of one entry."""
    for _, start, packed, _, method, _, entry in entries(data):
        if entry == name:
            part = data[start:start + packed]
            return zlib.decompress(part, -15) if method == 8 else part
    sys.exit("no entry " + name)


def signing_block(data):
    """The start of the APK signing block, or the start of the central directory without a block."""
    central, _ = directory(data)
    if data[central - 16:central] != b"APK Sig Block 42":
        return central
    return central - u64(data, central - 24) - 8


# [snippet:align]
def alignment(number):
    """The greatest power of two that divides an offset, up to 64 KB."""
    return min(number & -number, 65536) if number else 65536


def segments(data, start):
    """The smallest alignment of the loadable segments of an ELF file of 64 bits (p_align)."""
    header, count = start + u64(data, start + 32), u16(data, start + 56)
    return min(u64(data, header + 56 * i + 48) for i in range(count)
               if u32(data, header + 56 * i) == 1)
# [/snippet]


def layout(data):
    """Print the regions of the file in their order."""
    central, end = directory(data)
    block, cursor, checks = signing_block(data), 0, []
    print("%9s %7s %8s  %-8s %6s  %s" % ("start", "header", "data", "method", "align", "content"))

    def gap(until):
        """Bytes that belong to nothing."""
        if cursor < until:
            print("%9d %7s %8d  %-8s %6s  %s" % (cursor, "-", until - cursor, "-", "-", "(gap)"))

    for local, start, packed, size, method, flags, name in entries(data):
        gap(local)
        kind = {0: "stored", 8: "deflate"}.get(method, str(method))
        print("%9d %7d %8d  %-8s %6d  %s" % (local, start - local, packed, kind, alignment(start), name))
        cursor = start + packed + (16 if flags & 8 else 0)     # bit 3: sizes written after the data
        if name == "resources.arsc":
            checks.append((name, "stored, at a multiple of 4", method == 0 and start % 4 == 0))
        if name.startswith("lib/") and name.endswith(".so"):
            checks.append((name, "stored, at a multiple of 16384", method == 0 and start % 16384 == 0))
            if data[start:start + 5] == b"\x7fELF\2":
                checks.append((name, "ELF segments aligned on 16384", segments(data, start) >= 16384))
    gap(block)
    if block < central:
        print("%9d %7s %8d  %-8s %6s  %s" % (block, "-", central - block, "-", "-", "APK signing block"))
    print("%9d %7s %8d  %-8s %6s  %s" % (central, "-", end - central, "-", "-", "central directory"))
    print("%9d %7s %8d  %-8s %6s  %s" % (end, "-", len(data) - end, "-", "-", "end of central directory"))
    for name, text, good in checks:
        print("%-4s %s: %s" % ("ok" if good else "BAD", name, text))


# ---- the signing block

def pieces(data, start, end):
    """Cut a region in pieces that each begin with their length: a list of (start, end)."""
    found = []
    while start < end:
        size = u32(data, start)
        found.append((start + 4, start + 4 + size))
        start += 4 + size
    return found


def algorithm(number):
    """The name of a signature algorithm."""
    return "0x%04x %s" % (number, ALGORITHMS.get(number, "?"))


# [snippet:lineage]
def lineage(data, start, end):
    """The history of the keys: each level contains a certificate signed by the previous key."""
    levels = pieces(data, start + 4, end)               # after the version of the format
    for i, (at, _) in enumerate(levels, 1):
        signed = at + 4                                 # certificate, algorithm of the parent
        flags = u32(data, at + 4 + u32(data, at))
        names = [name for bit, name in enumerate(CAPABILITIES) if flags >> bit & 1]
        certificate = data[signed + 4:signed + 4 + u32(data, signed)]
        print("      level %d    SHA-256 %s" % (i, sha(certificate)))
        print("                 0x%02x: %s" % (flags, ", ".join(names)))
# [/snippet]


def attribute(data, start, end):
    """One additional attribute of a signer."""
    number = u32(data, start)
    if number == 0x3ba06f8c:
        print("    attribute    0x%08x proof of rotation" % number)
        lineage(data, start + 4, end)
        return
    value = u32(data, start + 4) if end - start >= 8 else 0
    text = {0xbeeff00d: "a signature of scheme v%d must exist",
            0x559f8b02: "a signature of scheme v3.1 must exist, from SDK %d",
            0xbf940529: "a signature of scheme v3.2 must exist, from SDK %d",
            0x9f06b79c: "a signature of scheme v3.2 must exist, up to SDK %d"}.get(number)
    print("    attribute    0x%08x %s" % (number, text % value if text else "%d bytes" % (end - start - 4)))


def signer(data, start, end, versions):
    """One signer of a scheme v2 or v3: signed data, versions of Android, signatures, public key."""
    signed = pieces(data, start, start + 4 + u32(data, start))[0]
    after = signed[1]
    first = pieces(data, signed[0], signed[0] + 4 + u32(data, signed[0]))[0]
    for at, stop in pieces(data, *first):
        digest = data[at + 8:stop].hex()
        print("    digest       %s: %s..." % (algorithm(u32(data, at)), digest[:32]))
    second = (first[1] + 4, first[1] + 4 + u32(data, first[1]))
    for at, stop in pieces(data, *second):
        print("    certificate  %d bytes, SHA-256 %s" % (stop - at, sha(data[at:stop])))
    at = second[1]
    if versions:
        print("    versions     SDK %d to %d" % (u32(data, at), u32(data, at + 4)))
        at, after = at + 8, after + 8
    for piece in pieces(data, at + 4, at + 4 + u32(data, at)):
        attribute(data, *piece)
    for at, stop in pieces(data, after + 4, after + 4 + u32(data, after)):
        print("    signature    %s, %d bytes" % (algorithm(u32(data, at)), stop - at - 8))
    after += 4 + u32(data, after)
    print("    public key   %d bytes" % u32(data, after))


def stamp(data, start):
    """The source stamp: a second identity that signs the digests of the schemes."""
    at = start + 4
    size = u32(data, at)
    print("    certificate  %d bytes, SHA-256 %s" % (size, sha(data[at + 4:at + 4 + size])))
    at += 4 + size
    schemes = [str(u32(data, a)) for a, _ in pieces(data, at + 4, at + 4 + u32(data, at))]
    print("    signs the digests of the schemes %s" % " ".join(schemes))


def block(data):
    """Print the pairs of the signing block."""
    central, _ = directory(data)
    at = signing_block(data)
    if at == central:
        print("no APK signing block")
        return
    print("APK signing block: %d bytes at %d" % (central - at, at))
    at += 8
    while at < central - 24:
        length, number = u64(data, at), u32(data, at + 8)
        print("pair 0x%08x %6d bytes  %s" % (number, length - 4, SCHEMES.get(number, "unknown")))
        value = at + 12
        if SCHEMES.get(number, "").startswith("scheme"):
            for i, piece in enumerate(pieces(data, value + 4, value + 4 + u32(data, value)), 1):
                print("  signer %d" % i)
                signer(data, *piece, number != 0x7109871a)
        elif number == 0x6dff800d:
            stamp(data, value)
        at += 8 + length


# ---- the chunks of the resources

def strings(data, pool):
    """Return the strings of a pool; each has its length first, in UTF-8 or in UTF-16."""
    count, utf8 = u32(data, pool + 8), u32(data, pool + 16) & 0x100
    base, found = pool + u32(data, pool + 20), []
    for i in range(count):
        at = base + u32(data, pool + 28 + 4 * i)
        if utf8:                                # the length in characters, then in bytes
            at += 2 if data[at] & 0x80 else 1
            size, at = data[at], at + 1
            if size & 0x80:
                size, at = (size & 0x7f) << 8 | data[at], at + 1
            # "modified UTF-8": a character above 0xffff is stored as two surrogates of 3 bytes
            found.append(data[at:at + size].decode("utf-8", "surrogatepass"))
        else:
            size, at = u16(data, at), at + 2
            if size & 0x8000:
                size, at = (size & 0x7fff) << 16 | u16(data, at), at + 2
            found.append(data[at:at + 2 * size].decode("utf-16-le"))
    return found


def pool_line(data, at):
    """Describe a pool of strings."""
    return "string pool, %d strings, %s, %d styles" % (
        u32(data, at + 8), "UTF-8" if u32(data, at + 16) & 0x100 else "UTF-16", u32(data, at + 12))


# [snippet:value]
def value(texts, kind, number):
    """The text of a Res_value: a type of 8 bits and 32 bits of data."""
    signed = number - (1 << 32) if number >> 31 else number
    if kind == 0x03:
        return '"%s"' % texts[number]
    if kind in (0x01, 0x07):                    # 07: the package number is not final
        return "@0x%08x" % number
    if kind in (0x02, 0x08):
        return "?0x%08x" % number
    if kind == 0x04:
        return "%g" % struct.unpack("<f", struct.pack("<I", number))[0]
    if kind in (0x05, 0x06):                    # 24 bits of mantissa, 2 of radix, 4 of unit
        radix = (1, 1 << 7, 1 << 15, 1 << 23)[number >> 4 & 3]
        units = ("px", "dp", "sp", "pt", "in", "mm") if kind == 5 else ("%", "%p")
        return "%g%s" % ((signed >> 8) / radix * (1 if kind == 5 else 100), units[number & 15])
    if kind == 0x12:
        return "true" if number else "false"
    if 0x1c <= kind <= 0x1f:
        return "#%08x" % number
    return str(signed) if kind == 0x10 else "0x%x" % number
# [/snippet]


def xml(data, name):
    """Print the chunks of a binary XML file: header (type, header size, size), then the content."""
    raw = content(data, name)
    print("%6d %6d  XML, %d bytes" % (0, u32(raw, 4), len(raw)))
    at, texts, ids = 8, [], []
    while at < len(raw):
        kind, body, size = u16(raw, at), at + u16(raw, at + 2), u32(raw, at + 4)
        line = "%6d %6d  " % (at, size)
        if kind == 0x0001:
            texts = strings(raw, at)
            print(line + pool_line(raw, at))
        elif kind == 0x0180:                    # string number i is the attribute ids[i]
            ids = [u32(raw, i) for i in range(body, at + size, 4)]
            print(line + "resource map, %d attributes" % len(ids))
        elif kind in (0x0100, 0x0101):
            print("%s%s namespace %s = %s" % (line, "start" if kind == 0x0100 else "end",
                                              texts[u32(raw, body)], texts[u32(raw, body + 4)]))
        elif kind == 0x0102:
            print("%sline %d: <%s>" % (line, u32(raw, at + 8), texts[u32(raw, body + 4)]))
            first, step, count = u16(raw, body + 8), u16(raw, body + 10), u16(raw, body + 12)
            for a in range(body + first, body + first + step * count, step):
                number = u32(raw, a + 4)
                print("%15s %s 0x%08x type 0x%02x = %s" % (
                    "", texts[number], ids[number] if number < len(ids) else 0, raw[a + 15],
                    value(texts, raw[a + 15], u32(raw, a + 16))))
        elif kind == 0x0103:
            print("%s</%s>" % (line, texts[u32(raw, body + 4)]))
        elif kind == 0x0104:
            print("%stext %s" % (line, value(texts, 3, u32(raw, body))))
        else:
            print("%schunk 0x%04x" % (line, kind))
        at += size


# [snippet:config]
def configuration(data, at):
    """The qualifiers of a ResTable_config, in the order of the directories; zero means "any"."""
    size, words = u32(data, at), []

    def field(offset, width, text):
        """Add a qualifier if the field exists in this version of the structure, and is set."""
        number = int.from_bytes(data[at + offset:at + offset + width], "little")
        if offset + width <= size and number:
            words.append(text(number))

    field(4, 2, lambda n: "mcc%d" % n)
    field(6, 2, lambda n: "mnc%d" % n)
    field(8, 2, lambda n: chr(n & 255) + chr(n >> 8))
    field(10, 2, lambda n: "r" + chr(n & 255) + chr(n >> 8))
    field(28, 1, lambda n: {0: "layout0x%02x" % n, 1: "ldltr"}.get(n >> 6, "ldrtl"))
    field(30, 2, lambda n: "sw%ddp" % n)
    field(32, 2, lambda n: "w%ddp" % n)
    field(34, 2, lambda n: "h%ddp" % n)
    field(12, 1, lambda n: ("?", "port", "land", "square")[n])
    field(29, 1, lambda n: {0x10: "notnight", 0x20: "night"}.get(n, "uimode0x%02x" % n))
    field(14, 2, lambda n: {0xfffe: "anydpi", 0xffff: "nodpi"}.get(n, "%ddpi" % n))
    field(24, 2, lambda n: "v%d" % n)
    return "-".join(words) or "default"
# [/snippet]


# [snippet:entries]
def type_entries(data, at):
    """The entries of a type chunk: a list of (index, offset). There are three forms of index."""
    flags, count, base = data[at + 9], u32(data, at + 12), at + u32(data, at + 16)
    index, found = at + u16(data, at + 2), []
    for i in range(count):
        if flags & 1:                           # sparse: pairs (index, offset / 4), sorted
            found.append((u16(data, index + 4 * i), base + 4 * u16(data, index + 4 * i + 2)))
        elif flags & 2:                         # 16 bits: offset / 4
            if u16(data, index + 2 * i) != 0xffff:
                found.append((i, base + 4 * u16(data, index + 2 * i)))
        elif u32(data, index + 4 * i) != NONE:  # 32 bits
            found.append((i, base + u32(data, index + 4 * i)))
    return found


def entry(data, at, texts, keys):
    """Return (name, form, value) of a ResTable_entry."""
    flags = u16(data, at + 2)
    if flags & 8:                               # compact: 8 bytes in all
        return keys[u16(data, at)], "compact", value(texts, flags >> 8, u32(data, at + 4))
    name = keys[u32(data, at + 4)]
    if not flags & 1:                           # full: the entry, then a Res_value
        v = at + u16(data, at)
        return name, "full", value(texts, data[v + 3], u32(data, v + 4))
    items, parent, count = [], u32(data, at + 8), u32(data, at + 12)
    first = at + u16(data, at)
    for m in range(first, first + 12 * count, 12):
        items.append("0x%08x=%s" % (u32(data, m), value(texts, data[m + 7], u32(data, m + 8))))
    prefix = "parent 0x%08x " % parent if parent else ""
    return name, "map", prefix + "{" + ", ".join(items) + "}"
# [/snippet]


def wide(data, at, size):
    """A fixed field of UTF-16 characters that ends with zeros."""
    return data[at:at + size].decode("utf-16-le").split("\0")[0]


def walk(data, table, only):
    """Read resources.arsc; print its structure (table) or its values (only: one ID, or None)."""
    raw = content(data, "resources.arsc")
    if table:
        print("%6d %6d  table, %d package(s)" % (0, u32(raw, 4), u32(raw, 8)))
    at, texts, keys, types, package = 12, [], [], [], None  # 0 is a shared library
    while at < len(raw):
        kind, body, size = u16(raw, at), at + u16(raw, at + 2), u32(raw, at + 4)
        line, step = "%6d %6d  " % (at, size), size
        if kind == 0x0001 and package is None:
            texts, line = strings(raw, at), line + "values: " + pool_line(raw, at)
        elif kind == 0x0001:
            line += pool_line(raw, at)
        elif kind == 0x0200:                    # a package contains the next chunks
            package, step = u32(raw, at + 8), body - at
            types = strings(raw, at + u32(raw, at + 268))
            keys = strings(raw, at + u32(raw, at + 276))
            line += "package 0x%02x %s" % (package, wide(raw, at + 12, 256))
        elif kind == 0x0202:
            masks = " ".join("0x%x" % u32(raw, body + 4 * i) for i in range(u32(raw, at + 12)))
            line += "type 0x%02x %s, varies with: %s" % (raw[at + 8], types[raw[at + 8] - 1], masks)
        elif kind == 0x0201:
            found, flags = type_entries(raw, at), raw[at + 9]
            form = "sparse" if flags & 1 else "16-bit offsets" if flags & 2 else "32-bit offsets"
            config = configuration(raw, at + 20)
            line += "  %s: %d values, %s" % (config, len(found), form)
            for i, offset in found:
                number = package << 24 | raw[at + 8] << 16 | i
                if not table and only in (None, number):
                    name, form, text = entry(raw, offset, texts, keys)
                    print("0x%08x %s/%s\n  %6d %-7s %s: %s" % (
                        number, types[raw[at + 8] - 1], name, offset, form, config, text))
        elif kind == 0x0203:
            line += "shared libraries: " + ", ".join(
                "0x%02x %s" % (u32(raw, i), wide(raw, i + 4, 256)) for i in range(body, at + size, 260))
        elif kind == 0x0204:                    # contains the policies
            line, step = line + 'overlayable "%s"' % wide(raw, at + 8, 512), body - at
        elif kind == 0x0205:
            line += "policy 0x%02x: %s" % (u32(raw, at + 8), " ".join(
                "0x%08x" % u32(raw, i) for i in range(body, at + size, 4)))
        else:
            line += "chunk 0x%04x" % kind
        if table:
            print(line)
        at += step


# ---- the signature v4

# [snippet:merkle]
def merkle_root(data, salt):
    """The root of the hash tree of fs-verity: SHA-256 of blocks of 4096 bytes, level by level."""
    salt = salt + bytes(-len(salt) % 64) if salt else b""   # padded to a block of SHA-256
    level = data
    while True:
        level = level + bytes(-len(level) % 4096)
        level = b"".join(hashlib.sha256(salt + level[i:i + 4096]).digest()
                         for i in range(0, len(level), 4096))
        if len(level) == 32:
            return level.hex()
# [/snippet]


def idsig(data, sig):
    """Print the signature v4 and compare its root hash with the content of the package."""
    hashing = 8                                 # after the version and the length
    size = u32(sig, 4)
    salt = sig[hashing + 9:hashing + 9 + u32(sig, hashing + 5)]
    root = sig[hashing + size - 32:hashing + size].hex()
    print("version %d, hash algorithm %d, blocks of %d bytes, salt of %d bytes"
          % (u32(sig, 0), u32(sig, hashing), 1 << sig[hashing + 4], len(salt)))
    print("root hash    %s, %s" % (root, "matches the file" if merkle_root(data, salt) == root else "WRONG"))
    infos = hashing + size
    at, end = infos + 4, infos + 4 + u32(sig, infos)
    number = 0
    while at < end:
        if number:                              # the other signers: v3.1, v3.2
            print("block 0x%08x %s" % (u32(sig, at), SCHEMES.get(u32(sig, at), "unknown")))
            at += 8
        fields = []
        for _ in range(4):                      # digest, certificate, additional data, public key
            length = u32(sig, at)
            fields.append(sig[at + 4:at + 4 + length])
            at += 4 + length
        print("  digest of the package  %s..." % fields[0].hex()[:32])
        print("  certificate  %d bytes, SHA-256 %s" % (len(fields[1]), sha(fields[1])))
        print("  signature    %s, %d bytes" % (algorithm(u32(sig, at)), u32(sig, at + 4)))
        at += 8 + u32(sig, at + 4)
        number += 1
    print("hash tree    %d bytes" % (u32(sig, end) if end < len(sig) else 0))


def main():
    """Read the command line."""
    args = sys.argv[1:]
    if len(args) < 2 or args[0] not in ("layout", "block", "xml", "table", "values", "idsig"):
        sys.exit("\n".join(__doc__.splitlines()[2:8]))
    sys.stdout.reconfigure(errors="surrogatepass")
    data = open(args[1], "rb").read()
    if args[0] == "layout":
        layout(data)
    elif args[0] == "block":
        block(data)
    elif args[0] == "xml":
        xml(data, args[2])
    elif args[0] == "idsig":
        idsig(data, open(args[1] + ".idsig", "rb").read())
    else:
        walk(data, args[0] == "table", int(args[2], 16) if len(args) > 2 else None)


main()
