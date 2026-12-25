#!/usr/bin/env python3
"""apk.py - look inside an APK, byte by byte, without the SDK.

Usage: apk.py zip FILE         the entries: offset of the data, compression, sizes, name
       apk.py sign FILE        the APK signing block: schemes, algorithms, certificate, and a
                               check of the digest of the content (not of the signature)
       apk.py manifest FILE    AndroidManifest.xml, decoded from binary XML

An APK is a ZIP archive. The signature schemes v2 and later sit between the entries and the
central directory. The structures of the binary XML are those of the header
frameworks/base/libs/androidfw/include/androidfw/ResourceTypes.h
"""
import hashlib
import struct
import sys
import zlib

# [snippet:ids]
# The blocks known by Android 17 (android.util.apk) and by apksigner. Other IDs are ignored.
BLOCKS = {
    0x7109871a: "scheme v2",
    0xf05368c0: "scheme v3",
    0x1b93ad61: "scheme v3.1, key rotation for recent versions",
    0x70e1c89f: "scheme v3.2, hybrid with ML-DSA",
    0x42726577: "padding to a multiple of 4096 bytes",
}
# [/snippet]
ALGORITHMS = {
    0x0101: "RSA-PSS with SHA-256", 0x0102: "RSA-PSS with SHA-512",
    0x0103: "RSA PKCS#1 with SHA-256", 0x0104: "RSA PKCS#1 with SHA-512",
    0x0201: "ECDSA with SHA-256", 0x0202: "ECDSA with SHA-512",
    0x0301: "DSA with SHA-256", 0x0421: "RSA PKCS#1, fs-verity",
    0x0423: "ECDSA, fs-verity", 0x0425: "DSA, fs-verity", 0x0501: "ML-DSA",
}


def u16(data, at):
    """An unsigned number of 16 bits, little-endian."""
    return struct.unpack_from("<H", data, at)[0]


def u32(data, at):
    """An unsigned number of 32 bits, little-endian."""
    return struct.unpack_from("<I", data, at)[0]


# [snippet:zip]
def directory(data):
    """Return (start of the central directory, start of its end record)."""
    end = data.rfind(b"PK\5\6")             # the record at the end of every ZIP archive
    return u32(data, end + 16), end


def entries(data):
    """Return a list of (name, method, compressed size, real size, offset of the data)."""
    at, end = directory(data)
    found = []
    while at < end and data[at:at + 4] == b"PK\1\2":
        method, packed, size = u16(data, at + 10), u32(data, at + 20), u32(data, at + 24)
        name_len, extra_len, comment_len = struct.unpack_from("<HHH", data, at + 28)
        local = u32(data, at + 42)          # the local header has its own name and padding
        start = local + 30 + u16(data, local + 26) + u16(data, local + 28)
        name = data[at + 46:at + 46 + name_len].decode()
        found.append((name, method, packed, size, start))
        at += 46 + name_len + extra_len + comment_len
    return found
# [/snippet]


# [snippet:block]
def signing_block(data):
    """Return (start of the block, [(ID, offset, size)...]); the start is None without a block."""
    central, _ = directory(data)
    if data[central - 16:central] != b"APK Sig Block 42":
        return None, []
    size = struct.unpack_from("<Q", data, central - 24)[0]
    start = central - size - 8
    at, pairs = start + 8, []
    while at < central - 24:
        length = struct.unpack_from("<Q", data, at)[0]
        pairs.append((u32(data, at + 8), at + 12, length - 4))
        at += 8 + length
    return start, pairs
# [/snippet]


# [snippet:digest]
def content_digest(data, start, name):
    """The digest of the schemes v2 and v3: a hash of the hashes of chunks of 1 MB."""
    central, end = directory(data)
    # The end record is hashed as if the signing block were not there.
    record = data[end:end + 16] + struct.pack("<I", start) + data[end + 20:]
    chunks = []
    for part in (data[:start], data[central:end], record):
        for i in range(0, len(part), 1 << 20):
            piece = part[i:i + (1 << 20)]
            chunks.append(hashlib.new(name, b"\xa5" + struct.pack("<I", len(piece)) + piece).digest())
    return hashlib.new(name, b"\x5a" + struct.pack("<I", len(chunks)) + b"".join(chunks)).hexdigest()
# [/snippet]


def show_signer(data, start, scheme, at):
    """Print the first signer of a block v2 or v3; every sequence begins with its length."""
    signed = at + 8 + 4                     # after the lengths of: signers, signer, signed data
    digests = signed + 4
    algorithm, size = u32(data, digests + 4), u32(data, digests + 8)
    digest = data[digests + 12:digests + 12 + size].hex()
    certificates = digests + u32(data, signed)
    length = u32(data, certificates + 4)
    certificate = data[certificates + 8:certificates + 8 + length]
    print("  algorithm    0x%04x %s" % (algorithm, ALGORITHMS.get(algorithm, "?")))
    if scheme != 0x7109871a:                # v3 adds the versions of Android concerned
        after = certificates + 4 + u32(data, certificates)
        print("  API levels   %d to %d" % (u32(data, after), u32(data, after + 4)))
    print("  certificate  %d bytes, SHA-256 %s" % (length, hashlib.sha256(certificate).hexdigest()))
    if algorithm in (0x0101, 0x0103, 0x0201, 0x0301, 0x0102, 0x0104, 0x0202):
        name = "sha512" if algorithm in (0x0102, 0x0104, 0x0202) else "sha256"
        good = content_digest(data, start, name) == digest
        print("  content      %s %s" % ("matches" if good else "DIFFERS FROM", digest))


def sign(data):
    """Print what the signing block contains."""
    names = [e[0] for e in entries(data)]
    v1 = any(n.startswith("META-INF/") and n.endswith(".SF") for n in names)
    print("scheme v1 (files META-INF/*.SF): %s" % ("yes" if v1 else "no"))
    start, pairs = signing_block(data)
    if start is None:
        print("no APK signing block")
        return
    central, _ = directory(data)
    print("APK signing block: %d bytes at offset %d" % (central - start, start))
    for number, at, size in pairs:
        print("0x%08x %6d bytes  %s" % (number, size, BLOCKS.get(number, "unknown, ignored")))
        if BLOCKS.get(number, "").startswith("scheme"):
            show_signer(data, start, number, at)


def strings(data, pool):
    """Return the strings of a pool: UTF-8 or UTF-16, each with its length first."""
    count, utf8 = u32(data, pool + 8), u32(data, pool + 16) & 0x100
    base, found = pool + u32(data, pool + 20), []
    for i in range(count):
        at = base + u32(data, pool + 28 + 4 * i)
        if utf8:                            # the length in characters, then in bytes
            at += 2 if data[at] & 0x80 else 1
            size, at = data[at], at + 1
            if size & 0x80:
                size, at = (size & 0x7f) << 8 | data[at], at + 1
            found.append(data[at:at + size].decode())
        else:
            size = u16(data, at)
            found.append(data[at + 2:at + 2 + 2 * size].decode("utf-16-le"))
    return found


def value(texts, raw, kind, number):
    """The text of an attribute: a string of the pool, or a typed value (Res_value)."""
    if kind == 0x03:
        return texts[number]
    if kind == 0x01:
        return "@0x%08x" % number           # a reference to resources.arsc
    if kind == 0x12:
        return "true" if number else "false"
    if kind == 0x10:
        return str(number - (1 << 32) if number >> 31 else number)
    return "0x%x" % number if raw == 0xffffffff else texts[raw]


# [snippet:xml]
def manifest(data):
    """Decode AndroidManifest.xml: a file of chunks, each with a type and a size."""
    _, method, packed, _, start = next(e for e in entries(data) if e[0] == "AndroidManifest.xml")
    xml = data[start:start + packed]
    if method == 8:
        xml = zlib.decompress(xml, -15)     # raw deflate, without a header
    at, depth, texts = 8, 0, []
    while at < len(xml):
        kind, header, size = struct.unpack_from("<HHI", xml, at)
        body = at + header
        if kind == 0x0001:                  # the pool of strings comes first
            texts = strings(xml, at)
        elif kind == 0x0102:                # start of an element, then its attributes
            line = "  " * depth + "<" + texts[u32(xml, body + 4)]
            first, step, count = struct.unpack_from("<HHH", xml, body + 8)
            for i in range(count):
                space, name, raw, _, _, vtype, number = struct.unpack_from(
                    "<IIIHBBI", xml, body + first + i * step)
                prefix = "" if space == 0xffffffff else "android:"
                line += ' %s%s="%s"' % (prefix, texts[name], value(texts, raw, vtype, number))
            print(line + ">")
            depth += 1
        elif kind == 0x0103:                # end of an element
            depth -= 1
            print("  " * depth + "</" + texts[u32(xml, body + 4)] + ">")
        at += size
# [/snippet]


def main():
    """Read the command line."""
    if len(sys.argv) != 3 or sys.argv[1] not in ("zip", "sign", "manifest"):
        sys.exit(__doc__.split("\n\n")[1])
    data = open(sys.argv[2], "rb").read()
    if sys.argv[1] == "zip":
        print("%10s %8s %10s %10s  %s" % ("offset", "method", "packed", "size", "name"))
        for name, method, packed, size, start in entries(data):
            kind = {0: "stored", 8: "deflate"}.get(method, str(method))
            print("%10d %8s %10d %10d  %s" % (start, kind, packed, size, name))
    elif sys.argv[1] == "sign":
        sign(data)
    else:
        manifest(data)


main()
