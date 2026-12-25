#!/usr/bin/env python3
"""abxread.py FILE - print an Android binary XML file (ABX) as text.

The system writes its state (packages.xml, settings, permissions) in this format since Android 12.
After the magic "ABX\\0", the file is a sequence of tokens. The low half of the first byte is the
event, the high half is the type of the value. Numbers are big endian. A name is written once,
then only its number is written.
"""
import base64
import struct
import sys

START_DOCUMENT, END_DOCUMENT, START_TAG, END_TAG, TEXT, ATTRIBUTE = 0, 1, 2, 3, 4, 15
NULL, STRING, INTERNED, HEX, BASE64, INT, INT_HEX, LONG, LONG_HEX, FLOAT, DOUBLE, TRUE, FALSE = \
    range(1, 14)


class Reader:
    """Reads the values of the format from a block of bytes."""

    def __init__(self, data):
        """Check the magic."""
        if data[:4] != b"ABX\0":
            sys.exit("not a binary XML file")
        self.data, self.at, self.names = data, 4, []

    def unpack(self, code):
        """Read one number: B, H, i, q... as in the module struct."""
        value = struct.unpack_from(">" + code, self.data, self.at)[0]
        self.at += struct.calcsize(">" + code)
        return value

    def raw(self):
        """Read a block of bytes with its length."""
        size = self.unpack("H")
        self.at += size
        return self.data[self.at - size:self.at]

    def name(self):
        """Read an interned string: a number, or 0xffff and a new string."""
        index = self.unpack("H")
        if index == 0xffff:
            self.names.append(self.raw().decode("utf-8", "replace"))
            return self.names[-1]
        return self.names[index]

    def value(self, kind):
        """Read a value of this type, and return its text."""
        if kind == STRING:
            return self.raw().decode("utf-8", "replace")
        if kind == INTERNED:
            return self.name()
        if kind == HEX:
            return self.raw().hex()
        if kind == BASE64:
            return base64.b64encode(self.raw()).decode()
        if kind in (INT, LONG):
            return str(self.unpack("i" if kind == INT else "q"))
        if kind in (INT_HEX, LONG_HEX):
            return f'{self.unpack("I" if kind == INT_HEX else "Q"):x}'
        if kind in (FLOAT, DOUBLE):  # whole numbers as Java does; for the others, the bits
            bits = self.unpack("4s" if kind == FLOAT else "8s")
            number = struct.unpack(">f" if kind == FLOAT else ">d", bits)[0]
            return f"{number:.1f}" if abs(number) < 1e6 and number == int(number) else "0x" + bits.hex()
        return {TRUE: "true", FALSE: "false"}.get(kind, "")


def escape(text):
    """Replace the characters that XML reserves."""
    return text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace('"', "&quot;")


def main():
    """Translate each token; an element without content is closed at once."""
    with open(sys.argv[1], "rb") as f:
        reader = Reader(f.read())
    depth, open_tag, after_text = 0, False, False
    out = ["<?xml version='1.0' encoding='UTF-8' standalone='yes' ?>"]
    while reader.at < len(reader.data):
        token = reader.unpack("B")
        event, kind = token & 15, token >> 4
        if event == ATTRIBUTE:
            name = reader.name()
            out.append(f' {name}="{escape(reader.value(kind))}"')
            continue
        text = reader.value(kind)
        if event == END_TAG:
            depth -= 1
            if open_tag:
                out.append(" />")
            else:
                out.append(("" if after_text else "\n" + "  " * depth) + f"</{text}>")
            open_tag = after_text = False
            continue
        if event not in (START_TAG, TEXT):
            continue
        if open_tag:
            out.append(">")
        open_tag = event == START_TAG
        if event == START_TAG:
            out.append("\n" + "  " * depth + "<" + text)
            depth += 1
        else:
            out.append(escape(text))
        after_text = event == TEXT
    print("".join(out))


if __name__ == "__main__":
    main()
