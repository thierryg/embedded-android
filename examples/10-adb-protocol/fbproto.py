#!/usr/bin/env python3
# fbproto.py - speak the fastboot protocol over TCP without fastboot
#
# Usage: fbproto.py HOST:PORT getvar NAME...
#        fbproto.py HOST:PORT flash PARTITION FILE
#        fbproto.py HOST:PORT command TEXT        for example: command reboot
import socket
import sys


# [snippet:fastboot]
class Fastboot:
    """A connection to a device in fastboot mode."""

    def __init__(self, address):
        """Connect, and exchange the version of the protocol."""
        host, port = address.rsplit(":", 1)
        self.link = socket.create_connection((host, int(port)), 60).makefile("rwb")
        self.link.write(b"FB01")
        self.link.flush()
        if not self.link.read(4).startswith(b"FB"):
            sys.exit("this is not fastboot")

    def write(self, data):
        """Send a packet: its length on eight bytes, big-endian, and its data."""
        self.link.write(len(data).to_bytes(8, "big") + data)
        self.link.flush()

    def command(self, text, data=None):
        """Send a command, then DATA if the device asks for it. Return the text after OKAY."""
        self.write(text.encode())
        while True:
            size = int.from_bytes(self.link.read(8), "big")
            packet = self.link.read(size).decode()
            kind, rest = packet[:4], packet[4:]
            if kind == "OKAY":
                return rest
            if kind == "DATA":
                self.write(data)
            elif kind in ("INFO", "TEXT"):
                print("(bootloader)", rest, file=sys.stderr)
            else:
                sys.exit(f"{text}: FAILED ({rest})" if size else "the connection was closed")
# [/snippet]


def main(args):
    """Run one command."""
    if len(args) < 3 or args[1] not in ("getvar", "flash", "command"):
        sys.exit("usage: fbproto.py HOST:PORT getvar NAME... | flash PARTITION FILE | "
                 "command TEXT")
    device = Fastboot(args[0])
    if args[1] == "getvar":
        for name in args[2:]:
            print(f"{name}: {device.command('getvar:' + name)}")
    elif args[1] == "command":
        print(device.command(args[2]))
    else:
        with open(args[3], "rb") as file:
            data = file.read()
        device.command(f"download:{len(data):08x}", data)
        device.command("flash:" + args[2])
        print(f"{args[2]}: {len(data)} bytes written")


if __name__ == "__main__":
    main(sys.argv[1:])
