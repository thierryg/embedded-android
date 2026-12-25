#!/usr/bin/env python3
"""aimg.py - look inside the images of Android without any tool of Android

Usage: aimg.py info FILE [SLOT]          describe a boot, vendor_boot, vbmeta, super, or sparse image
       aimg.py extract FILE NAME OUT     copy one part: kernel, ramdisk, dtb, bootconfig, or the
                                         name of a vendor ramdisk or of a partition in super
       aimg.py unsparse FILE OUT         sparse image to raw image
       aimg.py verify VBMETA             follow the chain of trust from vbmeta.img, with the other
                                         images of the same directory
"""
import hashlib
import os
import struct
import sys

ALGORITHMS = ("NONE", "SHA256_RSA2048", "SHA256_RSA4096", "SHA256_RSA8192", "SHA512_RSA2048",
              "SHA512_RSA4096", "SHA512_RSA8192", "MLDSA65", "MLDSA87")


def text(data):
    """A string in a field of fixed size ends at the first zero."""
    return data.split(b"\0")[0].decode("ascii", "replace")


def read(file, offset, size):
    """Read exactly size bytes at an offset, or stop."""
    file.seek(offset)
    data = file.read(size)
    if len(data) != size:
        sys.exit(f"{file.name}: truncated at {offset}")
    return data


def content(data):
    """Name a format by its first bytes."""
    if data[:4] == b"\x02\x21\x4c\x18":
        return "lz4"
    if data[:2] == b"\x1f\x8b":
        return "gzip"
    if data[0x202:0x206] == b"HdrS":
        return "bzImage"
    if data[0x38:0x3c] == b"ARM\x64":
        return "arm64 Image"
    if data[:4] == b"\xd0\x0d\xfe\xed":
        return "device tree"
    if data[:6] == b"070701":
        return "cpio"
    return "data"


# [snippet:boot]
def boot_parts(file):
    """boot.img and init_boot.img, header version 3 or 4: (name, offset, size) of each part."""
    kernel, ramdisk, version, _ = struct.unpack("<4I", read(file, 8, 16))
    header_version, = struct.unpack("<I", read(file, 40, 4))
    cmdline = text(read(file, 44, 1536))
    signature = struct.unpack("<I", read(file, 1580, 4))[0] if header_version == 4 else 0
    release = (version >> 25, version >> 18 & 127, version >> 11 & 127)
    patch = f"{2000 + (version >> 4 & 127)}-{version & 15:02}" if version & 2047 else "none"
    title = [f"boot image, header version {header_version}",
             f"Android {'.'.join(map(str, release))}, patch level {patch}", f"cmdline: {cmdline}"]
    parts, offset = [], 4096                        # the page is always 4096 bytes since version 3
    for name, size in (("kernel", kernel), ("ramdisk", ramdisk), ("signature", signature)):
        if size:
            parts.append((name, offset, size))
        offset += (size + 4095) // 4096 * 4096      # each part begins on a new page
    return title, parts
# [/snippet]


def vendor_boot_parts(file):
    """vendor_boot.img, header version 3 or 4: ramdisk fragments, device tree, bootconfig."""
    version, page, _, _, ramdisk = struct.unpack("<5I", read(file, 8, 20))
    cmdline = text(read(file, 28, 2048))
    header, dtb = struct.unpack("<2I", read(file, 2096, 8))
    table = entries = entry_size = bootconfig = 0
    if version == 4:
        table, entries, entry_size, bootconfig = struct.unpack("<4I", read(file, 2112, 16))
    pages = lambda size: (size + page - 1) // page * page
    start = pages(header)
    dtb_at = start + pages(ramdisk)
    table_at = dtb_at + pages(dtb)
    parts = []
    for i in range(entries):
        entry = read(file, table_at + i * entry_size, entry_size)
        size, offset, kind = struct.unpack("<3I", entry[:12])
        kind = ("none", "platform", "recovery", "dlkm")[kind]
        parts.append((text(entry[12:44]) or kind, start + offset, size))
    if not entries:
        parts.append(("ramdisk", start, ramdisk))
    parts += [("dtb", dtb_at, dtb), ("bootconfig", table_at + pages(table), bootconfig)]
    title = [f"vendor boot image, header version {version}", f"cmdline: {cmdline}"]
    return title, [p for p in parts if p[2]]


# [snippet:super]
def super_metadata(file, slot=0):
    """The metadata of super (liblp): one dictionary, with partitions as lists of extents."""
    geometry = read(file, 4096, 52)
    magic, _, checksum, max_size, slots, _ = struct.unpack("<2I32s3I", geometry)
    if magic != 0x616C4467:
        sys.exit(f"{file.name}: no geometry of super")
    ok = hashlib.sha256(geometry[:8] + bytes(32) + geometry[40:]).digest() == checksum
    start = 4096 * 3 + slot * max_size                # after a reserved page and two geometries
    header = read(file, start, 256)
    magic, major, minor, size = struct.unpack("<I2HI", header[:12])
    header = header[:size]
    ok &= hashlib.sha256(header[:12] + bytes(32) + header[44:]).digest() == header[12:44]
    tables_size, = struct.unpack("<I", header[44:48])
    tables = read(file, start + size, tables_size)
    ok &= hashlib.sha256(tables).digest() == header[48:80]

    def rows(at, layout):
        """The entries of one table; its descriptor is at this offset of the header."""
        offset, count, entry = struct.unpack("<3I", header[at:at + 12])
        return [struct.unpack_from(layout, tables, offset + i * entry) for i in range(count)]

    extents = rows(92, "<QIQI")                       # sectors, target type, first sector, device
    groups = [(text(name), size) for name, _, size in rows(104, "<36sIQ")]
    partitions = [(text(name), groups[group][0], extents[first:first + count])
                  for name, _, first, count, group in rows(80, "<36s4I")]
    device = rows(116, "<QIIQ36sI")[0]
    return {"version": f"{major}.{minor}", "slots": slots, "max_size": max_size, "ok": bool(ok),
            "partitions": partitions, "groups": groups, "size": device[3]}
# [/snippet]


# [snippet:sparse]
CHUNKS = {0xCAC1: "raw", 0xCAC2: "fill", 0xCAC3: "don't care", 0xCAC4: "crc32"}


def sparse_chunks(file):
    """The header of a sparse image, then for each chunk: type, blocks, offset of its data."""
    _, _, _, header, chunk_header, block, blocks, count, _ = struct.unpack("<I4H4I", read(file, 0, 28))
    chunks, offset = [], header
    for _ in range(count):
        kind, _, length, total = struct.unpack("<2H2I", read(file, offset, 12))
        chunks.append((CHUNKS[kind], length, offset + chunk_header))
        offset += total
    return block, blocks, chunks


def unsparse(source, target):
    """Write the raw image. Skipped blocks become holes: they take no space on the disk."""
    with open(source, "rb") as file, open(target, "wb") as out:
        block, blocks, chunks = sparse_chunks(file)
        for kind, length, offset in chunks:
            if kind == "raw":
                file.seek(offset)
                for _ in range(length):
                    out.write(file.read(block))
            elif kind == "fill":
                out.write(read(file, offset, 4) * (block // 4 * length))
            else:
                out.seek(length * block, os.SEEK_CUR)
        out.truncate(blocks * block)
# [/snippet]


# [snippet:vbmeta]
def vbmeta_struct(file):
    """The vbmeta data of a file: at its beginning, or where the footer in its last 64 bytes says."""
    offset = 0
    if read(file, 0, 4) != b"AVB0":
        size = os.fstat(file.fileno()).st_size
        footer = read(file, size - 64, 64)
        if footer[:4] != b"AVBf":
            return None
        offset, = struct.unpack(">Q", footer[20:28])
    header = read(file, offset, 256)
    names = ("auth_size", "aux_size", "algorithm", "hash_at", "hash_size", "sig_at", "sig_size",
             "key_at", "key_size", "_", "_", "desc_at", "desc_size", "rollback", "flags")
    meta = dict(zip(names, struct.unpack(">2QI11QI", header[12:124])))
    auth = read(file, offset + 256, meta["auth_size"])
    aux = read(file, offset + 256 + meta["auth_size"], meta["aux_size"])
    meta["algorithm"] = ALGORITHMS[meta["algorithm"]]
    meta["release"] = text(header[128:176])
    meta["hash"] = auth[meta["hash_at"]:][:meta["hash_size"]]
    meta["signature"] = auth[meta["sig_at"]:][:meta["sig_size"]]
    meta["key"] = aux[meta["key_at"]:][:meta["key_size"]]
    meta["signed"] = header + aux
    meta["descriptors"] = list(descriptors(aux[meta["desc_at"]:][:meta["desc_size"]]))
    return meta


def descriptors(data):
    """Decode the list of descriptors: a tag, a length, and a body aligned on 8 bytes."""
    while data:
        tag, length = struct.unpack(">2Q", data[:16])
        body, data = data[16:16 + length], data[16 + length:]
        if tag == 0:
            key, value = struct.unpack(">2Q", body[:16])
            yield {"type": "property", "name": body[16:16 + key].decode(),
                   "value": body[17 + key:17 + key + value].decode()}
        elif tag == 1:
            fields = struct.unpack(">I3Q3I2Q32s3I", body[:100])
            name, salt, digest = strings(body[164:], fields[10:13])
            yield {"type": "hashtree", "name": name.decode(), "size": fields[1], "tree": fields[2],
                   "hash": text(fields[9]), "salt": salt, "digest": digest, "fec": fields[8]}
        elif tag == 2:
            fields = struct.unpack(">Q32s3I", body[:52])
            name, salt, digest = strings(body[116:], fields[2:5])
            yield {"type": "hash", "name": name.decode(), "size": fields[0], "hash": text(fields[1]),
                   "salt": salt, "digest": digest}
        elif tag == 3:
            yield {"type": "cmdline", "name": "", "value": text(body[8:])}
        elif tag == 4:
            location, *lengths = struct.unpack(">3I", body[:12])
            name, key = strings(body[76:], lengths)
            yield {"type": "chain", "name": name.decode(), "location": location, "key": key}
# [/snippet]


def strings(data, lengths):
    """Cut a series of variable fields that follow each other."""
    for length in lengths:
        yield data[:length]
        data = data[length:]


def mib(size):
    """A size in MiB with one decimal, without rounding errors between languages."""
    tenths = size * 10 // 1048576
    return f"{tenths // 10}.{tenths % 10}"


def short(key):
    """The usual name of a public key: the beginning of its SHA-1."""
    return hashlib.sha1(key).hexdigest()[:12]


def show_super(meta):
    """Print the metadata of super as a table."""
    print(f"super image, metadata {meta['version']}, {meta['slots']} slots of {meta['max_size']} bytes, "
          f"checksums {'ok' if meta['ok'] else 'WRONG'}")
    used = 0
    for name, group, extents in meta["partitions"]:
        size = sum(e[0] for e in extents) * 512
        used += size
        where = " ".join(f"{e[2]}+{e[0]}" if e[1] == 0 else f"zero+{e[0]}" for e in extents)
        print(f"  {name:<16} {mib(size):>7} MiB  {where or '-'}")
    for name, size in meta["groups"]:
        print(f"  group {name:<36} {'no limit' if not size else mib(size) + ' MiB'}")
    print(f"  used {mib(used)} of {mib(meta['size'])} MiB")


def show_vbmeta(meta):
    """Print the header and the descriptors of a vbmeta structure."""
    print(f"vbmeta, {meta['algorithm']}, key {short(meta['key']) if meta['key'] else 'none'}, "
          f"rollback index {meta['rollback']}, flags {meta['flags']}")
    for d in meta["descriptors"]:
        line = f"  {d['type']:<9} {d['name']}"
        if d["type"] in ("property", "cmdline"):
            line += f" = {d['value']}"
        elif d["type"] == "chain":
            line += f" location {d['location']} key {short(d['key'])}"
        else:
            line += f" {d['size']} bytes {d['hash']} {d['digest'].hex()[:16]}"
        print(line)


def info(path, slot=0):
    """Recognize the image and describe it."""
    with open(path, "rb") as file:
        magic = read(file, 0, 8)
        if magic[:4] == b"\x3a\xff\x26\xed":
            block, blocks, chunks = sparse_chunks(file)
            print(f"sparse image, {len(chunks)} chunks, {blocks} blocks of {block} bytes")
            for kind, length, offset in chunks[:20]:
                print(f"  {kind:<10} {length:>8} blocks")
            return
        if magic[:4] == b"AVB0":
            show_vbmeta(vbmeta_struct(file))
            return
        if magic in (b"ANDROID!", b"VNDRBOOT"):
            title, parts = (boot_parts if magic == b"ANDROID!" else vendor_boot_parts)(file)
            print("\n  ".join(title))
            for name, offset, size in parts:
                kind = content(read(file, offset, min(size, 1024)))
                print(f"  {name:<10} offset {offset:>9} size {size:>9}  {kind}")
            meta = vbmeta_struct(file)
            if meta:
                show_vbmeta(meta)
            return
        if read(file, 4096, 4) != b"gDla":
            sys.exit(f"{path}: unknown image")
        show_super(super_metadata(file, slot))


def extract(path, name, out):
    """Copy one part of a boot image, or one partition of super, to a file."""
    with open(path, "rb") as file:
        magic = read(file, 0, 8)
        if magic == b"ANDROID!" or magic == b"VNDRBOOT":
            parts = (boot_parts if magic == b"ANDROID!" else vendor_boot_parts)(file)[1]
            pieces = [(offset, size) for part, offset, size in parts if part == name][:1]
        else:
            pieces = [(first * 512, sectors * 512)
                      for part, _, extents in super_metadata(file)["partitions"] if part == name
                      for sectors, _, first, _ in extents]
        if not pieces:
            sys.exit(f"{path}: no part {name}")
        with open(out, "wb") as target:
            for offset, size in pieces:
                file.seek(offset)
                while size:
                    data = file.read(min(size, 1 << 20))
                    target.write(data)
                    size -= len(data)


# [snippet:verify]
def signature_ok(meta):
    """Check the signature with the arithmetic of RSA: signature ^ 65537 mod n is the padded hash."""
    name = meta["algorithm"].split("_")[0].lower()
    digest = hashlib.new(name, meta["signed"]).digest()
    if digest != meta["hash"]:
        return False
    bits, = struct.unpack(">I", meta["key"][:4])
    modulus = int.from_bytes(meta["key"][8:8 + bits // 8], "big")
    value = pow(int.from_bytes(meta["signature"], "big"), 65537, modulus)
    asn1 = {"sha256": "3031300d060960864801650304020105000420",
            "sha512": "3051300d060960864801650304020305000440"}[name]
    tail = b"\0" + bytes.fromhex(asn1) + digest
    padding = b"\0\1" + b"\xff" * (bits // 8 - 2 - len(tail))
    return value.to_bytes(bits // 8, "big") == padding + tail


def salted(algorithm, salt, file, offset, size):
    """Hash the salt, then a part of a file."""
    h = hashlib.blake2b(salt, digest_size=32) if algorithm == "blake2b-256" else hashlib.new(algorithm, salt)
    file.seek(offset)
    while size:
        data = file.read(min(size, 1 << 20))
        h.update(data)
        size -= len(data)
    return h.digest()


def verify(path, expected_key=None, depth=0):
    """Verify a vbmeta structure, then everything that it vouches for. Return False on failure."""
    folder, margin = os.path.dirname(path) or ".", "  " * depth
    name = os.path.basename(path)[:-4]
    with open(path, "rb") as file:
        meta = vbmeta_struct(file)
    good = signature_ok(meta) and expected_key in (None, meta["key"])
    print(f"{margin}{name}: signature {'ok' if good else 'WRONG'}, {meta['algorithm']}, "
          f"key {short(meta['key'])}, rollback index {meta['rollback']}")
    for d in meta["descriptors"]:
        if d["type"] == "chain":
            good &= verify(f"{folder}/{d['name']}.img", d["key"], depth + 1)
        elif d["type"] == "hash":
            with open(f"{folder}/{d['name']}.img", "rb") as file:
                same = salted(d["hash"], d["salt"], file, 0, d["size"]) == d["digest"]
            print(f"{margin}  {d['name']}: hash of {d['size']} bytes {'ok' if same else 'WRONG'}")
            good &= same
        elif d["type"] == "hashtree":
            with open(f"{folder}/super.img", "rb") as file:
                extents = [e for p in super_metadata(file)["partitions"] if p[0] == d["name"] + "_a"
                           for e in p[2]]
                # The first block of the tree is its root; dm-verity checks the others when they are read.
                same = salted(d["hash"], d["salt"], file, extents[0][2] * 512 + d["tree"], 4096) == d["digest"]
            print(f"{margin}  {d['name']}: root of the hash tree {'ok' if same else 'WRONG'} ({d['hash']})")
            good &= same
    return good
# [/snippet]


def main(argv):
    """Call the command named on the command line."""
    if len(argv) in (3, 4) and argv[1] == "info":
        info(argv[2], int(argv[3]) if len(argv) == 4 else 0)
    elif len(argv) == 5 and argv[1] == "extract":
        extract(argv[2], argv[3], argv[4])
    elif len(argv) == 4 and argv[1] == "unsparse":
        unsparse(argv[2], argv[3])
    elif len(argv) == 3 and argv[1] == "verify":
        sys.exit(0 if verify(argv[2]) else 1)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv)
