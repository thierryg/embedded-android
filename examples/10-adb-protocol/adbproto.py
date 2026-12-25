#!/usr/bin/env python3
# adbproto.py - speak the protocols of adb without adb
#
# Usage: adbproto.py version | devices | shell COMMAND | pull REMOTE LOCAL | push LOCAL REMOTE
#        adbproto.py direct HOST:PORT SERVICE [KEY.pem]
# The first commands talk to the adb server (ADB_SERVER, default 127.0.0.1:5037), and to the
# device ANDROID_SERIAL. "direct" talks to adbd itself, and prints every message on stderr.
import os
import re
import socket
import struct
import subprocess
import sys


def dial(address):
    """Open a TCP connection to HOST:PORT; return a file object for both directions."""
    host, port = address.rsplit(":", 1)
    return socket.create_connection((host, int(port)), 20).makefile("rwb")


def exactly(link, size):
    """Read SIZE bytes, or stop if the connection ends before."""
    data = link.read(size)
    if len(data) != size:
        sys.exit("the connection was closed")
    return data


# [snippet:server]
def ask(link, request):
    """Send a request to the adb server: four hexadecimal digits, then the text."""
    link.write(b"%04x%s" % (len(request.encode()), request.encode()))
    link.flush()
    if exactly(link, 4) != b"OKAY":
        sys.exit("error: " + answer(link))


def answer(link):
    """Read a text with its length, the form of the answers of the server."""
    return exactly(link, int(exactly(link, 4), 16)).decode()


def host(request):
    """A request to the server itself."""
    link = dial(os.environ.get("ADB_SERVER") or "127.0.0.1:5037")
    ask(link, request)
    return answer(link)


def service(name):
    """Connect to a service of adbd. After the second OKAY, the server only copies bytes."""
    link = dial(os.environ.get("ADB_SERVER") or "127.0.0.1:5037")
    serial = os.environ.get("ANDROID_SERIAL")
    ask(link, f"host:transport:{serial}" if serial else "host:transport-any")
    ask(link, name)
    return link
# [/snippet]


# [snippet:shell]
def shell(command):
    """Run a command: packets of one byte (the stream), four bytes (the length), and the data."""
    link = service("shell,v2,raw:" + command)
    link.write(struct.pack("<BI", 4, 0))            # 4: close the standard input
    link.flush()
    while True:
        stream, size = struct.unpack("<BI", exactly(link, 5))
        data = exactly(link, size)
        if stream == 3:                             # 3: the exit status, one byte
            return data[0]
        output = sys.stdout if stream == 1 else sys.stderr
        output.buffer.write(data)
        output.flush()
# [/snippet]


# [snippet:sync]
def request(link, name, text):
    """A request of the sync service: four letters, a length (little-endian), a text."""
    link.write(name + struct.pack("<I", len(text)) + text)


def reply(link):
    """The four letters and the number that begin each reply; FAIL is followed by a message."""
    link.flush()
    name, value = struct.unpack("<4sI", exactly(link, 8))
    if name == b"FAIL":
        sys.exit("error: " + exactly(link, value).decode())
    return name, value


def pull(remote, local):
    """Copy a file from the device."""
    link = service("sync:")
    request(link, b"RECV", remote.encode())
    name, size = reply(link)
    with open(local, "wb") as file:
        while name == b"DATA":
            file.write(exactly(link, size))
            name, size = reply(link)


def push(local, remote):
    """Copy a file to the device, with its mode and its date."""
    link = service("sync:")
    status = os.stat(local)
    request(link, b"SEND", f"{remote},{status.st_mode}".encode())
    with open(local, "rb") as file:
        while data := file.read(65536):
            request(link, b"DATA", data)
    link.write(b"DONE" + struct.pack("<I", int(status.st_mtime)))
    reply(link)
# [/snippet]


# [snippet:direct]
def send(link, command, arg0, arg1, data=b""):
    """Write a message: a header of six words, and the data. Print it."""
    number, = struct.unpack("<I", command)
    link.write(struct.pack("<6I", number, arg0, arg1, len(data), sum(data), number ^ 0xffffffff))
    link.write(data)
    link.flush()
    show("->", command, arg0, arg1, data)


def receive(link):
    """Read a message; return its command, its two arguments, and its data."""
    command, arg0, arg1, size, _, _ = struct.unpack("<4s5I", exactly(link, 24))
    data = exactly(link, size)
    show("<-", command, arg0, arg1, data)
    return command, arg0, arg1, data


def direct(address, name, key=None):
    """Connect to adbd, prove who we are if it asks, and copy the output of one service."""
    link = dial(address)
    send(link, b"CNXN", 0x01000001, 1 << 20, b"host::features=shell_v2,cmd")
    command, kind, _, data = receive(link)
    if command == b"AUTH" and key:                  # kind 1: sign these 20 random bytes
        send(link, b"AUTH", 2, 0, sign(data, key))
        command, kind, _, data = receive(link)
    if command != b"CNXN":
        sys.exit("adbd refuses: " + command.decode())
    send(link, b"OPEN", 1, 0, name.encode() + b"\0")        # 1: our number for this stream
    while True:
        command, theirs, _, data = receive(link)
        if command == b"CLSE":
            return
        if command == b"WRTE":
            sys.stdout.buffer.write(data)
            sys.stdout.flush()
            send(link, b"OKAY", 1, theirs)          # adbd waits for this before the next one
# [/snippet]


def sign(token, key):
    """The signature of the token with an RSA key (PEM): the token takes the place of a SHA-1."""
    command = ["openssl", "pkeyutl", "-sign", "-inkey", key, "-pkeyopt", "digest:sha1"]
    return subprocess.run(command, input=token, stdout=subprocess.PIPE, check=True).stdout


def show(way, command, arg0, arg1, data):
    """Print a message on one line, with the beginning of its data."""
    text = re.sub(r"[^ -~]", ".", data[:40].decode("latin-1"))
    if command == b"AUTH":
        text = "..."
    print(f"{way} {command.decode()} {arg0:x} {arg1:x} {len(data):5} {text}".rstrip(),
          file=sys.stderr)


def main(args):
    """Run one command."""
    name, args = (args[0], args[1:]) if args else ("", [])
    if (name, len(args)) == ("version", 0):
        print(int(host("host:version"), 16))
    elif (name, len(args)) == ("devices", 0):
        print(host("host:devices"), end="")
    elif name == "shell" and args:
        return shell(" ".join(args))
    elif (name, len(args)) == ("pull", 2):
        pull(*args)
    elif (name, len(args)) == ("push", 2):
        push(*args)
    elif name == "direct" and len(args) in (2, 3):
        direct(*args)
    else:
        sys.exit("usage: adbproto.py version | devices | shell COMMAND | pull REMOTE LOCAL | "
                 "push LOCAL REMOTE | direct HOST:PORT SERVICE [KEY.pem]")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
