#!/bin/bash
# abxread.sh FILE - print an Android binary XML file (ABX) as text.
#
# The system writes its state (packages.xml, settings, permissions) in this format since Android 12.
# After the magic "ABX\0", the file is a sequence of tokens. The low half of the first byte is the
# event, the high half is the type of the value. Numbers are big endian. A name is written once,
# then only its number is written. Same output as abxread.py.
set -euo pipefail
export LC_ALL=C
[ "$(head -c 3 "$1")" = ABX ] || { echo "not a binary XML file" >&2; exit 1; }

# od writes the file as decimal bytes; awk keeps them in the array b, and "at" is the position.
od -An -v -t u1 -w32 "$1" | awk '
{ for (i = 1; i <= NF; i++) b[n++] = $i }

# number(bytes): an unsigned number, exact up to 6 bytes
function number(size,  v) { v = 0; while (size-- > 0) v = v * 256 + b[at++]; return v }

# raw(): a block of bytes with its length, as text
function raw(  size, text) {
    size = number(2); text = ""
    while (size-- > 0) text = text sprintf("%c", b[at++])
    return text
}

# name(): an interned string: a number, or 65535 and a new string
function name(  k) { k = number(2); if (k == 65535) { names[count++] = raw(); k = count - 1 } return names[k] }

# hex(bytes, strip): hexadecimal text; strip=1 removes the zeros at the left
function hex(size, strip,  t) {
    t = ""; while (size-- > 0) t = t sprintf("%02x", b[at++])
    if (strip) { sub(/^0+/, "", t); if (t == "") t = "0" }
    return t
}

# signed(bytes): a signed number of 4 or 8 bytes. awk has only 53 exact bits, so a number of 64 bits
# is multiplied and added in parts of six digits.
function signed(size,  neg, i, k, carry, v, p0, p1, p2, p3) {
    neg = b[at] > 127; p0 = p1 = p2 = p3 = 0
    for (i = 0; i < size; i++) {
        v = p0 * 256 + (neg ? 255 - b[at] : b[at]); at++
        p0 = v % 1000000; carry = int(v / 1000000)
        v = p1 * 256 + carry; p1 = v % 1000000; carry = int(v / 1000000)
        v = p2 * 256 + carry; p2 = v % 1000000; p3 = p3 * 256 + int(v / 1000000)
    }
    if (neg && ++p0 == 1000000) { p0 = 0; if (++p1 == 1000000) { p1 = 0; if (++p2 == 1000000) { p2 = 0; p3++ } } }
    v = sprintf("%d%06d%06d%06d", p3, p2, p1, p0); sub(/^0+/, "", v)
    return (neg ? "-" : "") (v == "" ? "0" : v)
}

# real(bytes): a float or a double: whole numbers as Java does; for the others, the bits
function real(size,  start, sign, power, bias, v, i, first) {
    start = at; sign = b[at] > 127 ? "-" : ""
    if (size == 4) { bias = 127; first = 2; power = b[at] % 128 * 2 + int(b[at + 1] / 128); v = 1 + b[at + 1] % 128 / 128 }
    else { bias = 1023; first = 2; power = b[at] % 128 * 16 + int(b[at + 1] / 16); v = 1 + b[at + 1] % 16 / 16 }
    for (i = first; i < size; i++) v += b[at + i] / (size == 4 ? 128 : 16) / 256 ^ (i - 1)
    if (power == 0) v = 0; else v *= 2 ^ (power - bias)
    if (v < 1000000 && v == int(v)) { at += size; return sign sprintf("%.1f", v) }
    at = start
    return "0x" hex(size, 0)
}

# base64(): a block of bytes with its length, in base 64
function base64(  size, t, v, left, abc) {
    abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    size = number(2); t = ""
    for (; size > 0; size -= 3) {
        left = size < 3 ? size : 3
        v = b[at++] * 65536 + (left > 1 ? b[at++] : 0) * 256 + (left > 2 ? b[at++] : 0)
        t = t substr(abc, int(v / 262144) + 1, 1) substr(abc, int(v / 4096) % 64 + 1, 1) \
              (left > 1 ? substr(abc, int(v / 64) % 64 + 1, 1) : "=") (left > 2 ? substr(abc, v % 64 + 1, 1) : "=")
    }
    return t
}

# value(type): the text of a value; the types are in the order of BinaryXmlSerializer.java
function value(kind) {
    if (kind == 2) return raw()
    if (kind == 3) return name()
    if (kind == 4) return hex(number(2), 0)
    if (kind == 5) return base64()
    if (kind == 6 || kind == 8) return signed(kind == 6 ? 4 : 8)
    if (kind == 7 || kind == 9) return hex(kind == 7 ? 4 : 8, 1)
    if (kind == 10 || kind == 11) return real(kind == 10 ? 4 : 8)
    return kind == 12 ? "true" : kind == 13 ? "false" : ""
}

# escape(text): replace the characters that XML reserves
function escape(t) {
    gsub(/&/, "\\&amp;", t); gsub(/</, "\\&lt;", t); gsub(/>/, "\\&gt;", t); gsub(/"/, "\\&quot;", t)
    return t
}
function indent(d) { return "\n" sprintf("%" (2 * d) "s", "") }

END {
    printf "<?xml version=\047 1.0\047 encoding=\047UTF-8\047 standalone=\047yes\047 ?>"
    at = 4
    while (at < n) {
        token = b[at++]; event = token % 16; kind = int(token / 16)
        if (event == 15) { key = name(); printf " %s=\"%s\"", key, escape(value(kind)); continue }
        text = value(kind)
        if (event == 3) {
            depth--
            if (opened) printf " />"
            else printf "%s</%s>", (after ? "" : indent(depth)), text
            opened = after = 0
        } else if (event == 2 || event == 4) {
            if (opened) printf ">"
            opened = event == 2; after = event == 4
            if (event == 2) printf "%s<%s", indent(depth++), text
            else printf "%s", escape(text)
        }
    }
    print ""
}' | sed "1s/version=' 1.0'/version='1.0'/"
