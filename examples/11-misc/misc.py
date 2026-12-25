#!/usr/bin/env python3
"""misc.py - decode the partition "misc", the mailbox between Android and the bootloader.

usage: misc.py IMAGE       a copy of /dev/block/by-name/misc

Layout (bootable/recovery/bootloader_message, hardware/interfaces/boot/1.1/default):
       0  bootloader_message, 2 KiB: command, status, recovery arguments
    2048  bootloader_control, 32 bytes: the A/B slots, when the reference boot HAL is used
   32768  system space, blocks of 64 bytes: Virtual A/B, memory tagging, kernel command line
"""
import struct
import sys
import zlib

MERGE = ("none", "unknown", "snapshotted", "merging", "cancelled")
SYSTEM = ((0x56740AB0, "virtual_ab"), (0x5AFEFE5A, "memtag"), (0x6AB5110C, "kcmdline"),
          (0x736D6F72, "misctrl"), (0x6D677369, "gsi"))


def text(field):
    """Return a C string stored in a fixed size field."""
    value = field.split(b"\0")[0].decode("ascii", "replace")
    return value.strip().replace("\n", " ") or "(empty)"


# [snippet:slots]
def slots(block):
    """Print the A/B control block: priority, tries left, successful boot of each slot."""
    magic, version, bits = struct.unpack_from("<IBB", block, 4)
    if magic != 0x42414342:                     # "BCAB"
        print("slots     : no control block")
        return
    good = zlib.crc32(block[:28]) == struct.unpack_from("<I", block, 28)[0]
    print(f"slots     : version {version}, {bits & 7} slots, active {text(block[:4])}, "
          f"CRC {'good' if good else 'BAD'}")
    for i in range(bits & 7):
        first, second = block[12 + 2 * i], block[13 + 2 * i]
        print(f"  slot {'abcd'[i]}  : priority {first & 15}, tries left {first >> 4 & 7}, "
              f"successful {first >> 7}, verity corrupted {second & 1}")
# [/snippet]


def main():
    """Decode the three areas of the image."""
    if len(sys.argv) != 2:
        sys.exit(__doc__.strip())
    with open(sys.argv[1], "rb") as f:
        misc = f.read(65536)
    print("command   :", text(misc[0:32]))
    print("status    :", text(misc[32:64]))
    print("recovery  :", text(misc[64:832]))
    slots(misc[2048:2080])
    for i, (expected, name) in enumerate(SYSTEM):
        block = misc[32768 + 64 * i:32832 + 64 * i]
        version, magic = struct.unpack_from("<BI", block)
        if magic != expected:
            print(f"{name:10}: not written")
        elif name == "virtual_ab":
            print(f"{name:10}: version {version}, merge status {MERGE[block[5]]}, source slot {block[6]}")
        else:
            print(f"{name:10}: version {version}, value 0x{block[5]:02x}")


main()
