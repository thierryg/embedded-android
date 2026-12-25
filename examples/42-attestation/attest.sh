#!/bin/bash
# attest.sh - read a chain of attestation certificates: who signed it, and what it certifies.
#
# Usage: attest.sh FILE        FILE: certificates in PEM format, the key first (other lines are ignored)
#
# The same as attest.py, with openssl for the ASN.1, and awk.
set -euo pipefail
[ $# = 1 ] || { sed -n '4p' "$0" | cut -c3- >&2; exit 1; }
work=$(mktemp -d); trap 'rm -r "$work"' EXIT
awk -v work="$work" '/^-----BEGIN CERTIFICATE/ { n++; on = 1 } on { print > (work "/" n) } /^-----END/ { on = 0 }' "$1"
count=$(find "$work" -type f | wc -l)
[ "$count" -gt 0 ] || { echo "attest: no certificate" >&2; exit 1; }
for ((i = 1; i <= count; i++)); do
    echo "$i $(openssl x509 -in "$work/$i" -noout -subject -enddate -dateopt iso_8601 | paste -sd, | sed 's/,notAfter/, notAfter/')"
    [ $i = 1 ] || cat "$work/$i" >> "$work/all"
done
if openssl verify -CAfile "$work/$count" -untrusted "$work/all" "$work/1" >/dev/null 2>&1; then
    echo "signatures: valid up to the last certificate"
else
    echo "signatures: WRONG"
fi

# [snippet:extension]
# The content of the extension is an ASN.1 structure in an octet string: parse it at its offset.
at=$(openssl asn1parse -in "$work/1" | grep -A1 ':1\.3\.6\.1\.4\.1\.11129\.2\.1\.17$' | tail -1 | cut -d: -f1 | tr -d ' ')
[ -n "$at" ] || { echo "attest: the first certificate has no attestation" >&2; exit 1; }
openssl asn1parse -in "$work/1" -strparse "$at" > "$work/asn1"
# The identity of the application is one more structure in an octet string.
application=$(grep -A1 'cont \[ 709 \]' "$work/asn1" | tail -1 | cut -d: -f1 | tr -d ' ' || true)
openssl asn1parse -in "$work/1" -strparse "$at" -noout -out "$work/der"
[ -z "$application" ] || openssl asn1parse -inform DER -in "$work/der" -strparse "$application" > "$work/application"
# [/snippet]

# number, hex: decode the lines of asn1parse; the depth and the tag drive the rest
awk -v application="$work/application" '
function number(hex, n, i) { n = 0; for (i = 1; i <= length(hex); i++) n = n * 16 + index("123456789ABCDEF", substr(hex, i, 1)); return n }
function name(list, value, parts, n) { n = split(list, parts, "|"); return value + 1 <= n && parts[value + 1] != "" ? parts[value + 1] : value }
function algorithm(v) { return v == 1 ? "RSA" : v == 3 ? "EC" : v == 4 ? "ML-DSA" : v == 32 ? "AES" : v == 128 ? "HMAC" : v }
function value(tag, v) {
    if (tag == 1) return name("encrypt|decrypt|sign|verify||wrap|agree|attest", v)
    if (tag == 2) return algorithm(v)
    if (tag == 5) return name("none|MD5|SHA-1|SHA-224|SHA-256|SHA-384|SHA-512", v)
    if (tag == 10) return name("P-224|P-256|P-384|P-521", v)
    if (tag == 11) return name("|ML-DSA-65|ML-DSA-87", v)
    if (tag == 702) return name("generated in the device|derived|imported", v)
    if (tag == 705) return int(v / 10000) "." int(v / 100) % 100 "." v % 100
    if (tag == 701) return strftime("%Y-%m-%d %H:%M:%S UTC", int(v / 1000), 1)
    return v
}
function print_application(line, first, packages) {
    first = 1
    while ((getline line < application) > 0) {
        if (line ~ /prim: OCTET STRING/ && line ~ /d=3/) { sub(/.*STRING *:/, "", line); package = line }
        else if (line ~ /prim: INTEGER/) { sub(/.*:/, "", line); show(package ", version " number(line)) }
        else if (line ~ /prim: OCTET STRING/) { sub(/.*:/, "", line); show("signer " tolower(line)) }
    }
}
function show(line) { printf "%s%s\n", open ? open : sprintf("%24s", ""), line; open = "" }
function finish() { if (open) show(joined != "" ? joined : "yes"); joined = "" }
BEGIN {
    split("1 purpose|2 algorithm|3 key size|5 digest|6 padding|10 curve|11 variant|303 rollback resistance|305 early boot only|405 usage count limit|503 no user needed|504 user authentication|505 timeout|509 unlocked device|701 created|702 origin|704 root of trust|705 os version|706 os patch|709 application|718 vendor patch|719 boot patch|724 modules hash", list, "|")
    for (i in list) { split(list[i], word, " "); titles[word[1]] = substr(list[i], length(word[1]) + 2) }
    levels = "software|trusted environment|StrongBox"
}
{
    depth = $0; sub(/.*d=/, "", depth); depth = depth + 0
    content = ""; if (match($0, /prim: .*:/)) content = substr($0, RSTART + RLENGTH)
}
depth == 1 {
    finish(); field++
    if (field <= 4) head[field] = number(content)
    if (field == 4) print "attestation version " head[1] ", " name(levels, head[2]) "; KeyMint version " head[3] ", " name(levels, head[4])
    if (field == 5) { sub(/.*STRING *:/, ""); print "challenge: " $0 }
    if (field == 7) print "enforced by Keystore:"
    if (field == 8) print "enforced by the secure hardware:"
}
depth == 2 && /cont \[/ {
    finish(); tag = $0; sub(/.*\[ */, "", tag); tag = tag + 0; step = 0
    open = sprintf("    %-20s", tag in titles ? titles[tag] : "tag " tag)
    if (tag == 709) print_application()
    next
}
depth >= 3 && open != "" && /prim: (INTEGER|ENUMERATED)/ && tag != 704 { joined = joined (joined != "" ? ", " : "") value(tag, number(content)) }
depth == 3 && tag == 724 { joined = tolower(content) }
depth == 4 && tag == 704 {
    step++
    if (step == 1) key = tolower(content)
    if (step == 2) locked = content + 0
    if (step == 3) state = number(content)
    if (step == 4) {
        show("bootloader " (locked ? "locked" : "unlocked") ", " name("verified (green)|self-signed (yellow)|unverified (orange)|failed (red)", state))
        show("key    " key); show("digest " tolower(content))
    }
}
END { finish() }' "$work/asn1"
