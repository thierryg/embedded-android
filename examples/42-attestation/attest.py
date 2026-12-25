#!/usr/bin/env python3
"""attest.py - read a chain of attestation certificates: who signed it, and what it certifies.

Usage: attest.py FILE        FILE: certificates in PEM format, the key first (other lines are ignored)

The signatures are verified by openssl; the root is only *named*: a server must compare it with the
roots published by Google or by the manufacturer. attest.sh does the same in bash.
"""
import base64
import re
import subprocess
import sys
import tempfile
import time

# [snippet:tags]
# The tags of hardware/interfaces/security/keymint/aidl/.../Tag.aidl that a certificate may contain.
TAGS = {1: 'purpose', 2: 'algorithm', 3: 'key size', 5: 'digest', 6: 'padding', 10: 'curve', 11: 'variant',
        303: 'rollback resistance', 305: 'early boot only', 405: 'usage count limit',
        503: 'no user needed', 504: 'user authentication', 505: 'timeout', 509: 'unlocked device',
        701: 'created', 702: 'origin', 704: 'root of trust', 705: 'os version', 706: 'os patch',
        709: 'application', 718: 'vendor patch', 719: 'boot patch', 724: 'modules hash'}
VALUES = {1: ['encrypt', 'decrypt', 'sign', 'verify', '', 'wrap', 'agree', 'attest'],
          2: {1: 'RSA', 3: 'EC', 4: 'ML-DSA', 32: 'AES', 128: 'HMAC'}, 10: ['P-224', 'P-256', 'P-384', 'P-521'],
          11: ['', 'ML-DSA-65', 'ML-DSA-87'],
          5: ['none', 'MD5', 'SHA-1', 'SHA-224', 'SHA-256', 'SHA-384', 'SHA-512'],
          702: ['generated in the device', 'derived', 'imported']}
LEVELS = ['software', 'trusted environment', 'StrongBox']
STATES = ['verified (green)', 'self-signed (yellow)', 'unverified (orange)', 'failed (red)']
# [/snippet]
OID = bytes.fromhex('060a2b06010401d679020111')  # 1.3.6.1.4.1.11129.2.1.17


# [snippet:der]
def der(data):
    """Read ASN.1 values in DER: a list of (tag number, constructed, content)."""
    at, values = 0, []
    while at < len(data):
        constructed, tag = bool(data[at] & 0x20), data[at] & 0x1f
        at += 1
        if tag == 0x1f:                                 # a number in groups of seven bits
            tag = 0
            while True:
                tag = tag << 7 | data[at] & 0x7f
                at += 1
                if not data[at - 1] & 0x80:
                    break
        length = data[at]
        at += 1
        if length & 0x80:                               # the length is in the next bytes
            count = length & 0x7f
            length = int.from_bytes(data[at:at + count], 'big')
            at += count
        values.append((tag, constructed, data[at:at + length]))
        at += length
    return values
# [/snippet]


def name(table, number):
    """The name of a value, or its number."""
    if isinstance(table, dict):
        return table.get(number, str(number))
    return table[number] if number < len(table) and table[number] else str(number)


def text(tag, content):
    """The value of an authorization in one line."""
    values = der(content)
    _, constructed, inner = values[0]
    if tag == 704:
        key, locked, state, digest = [value[2] for value in der(inner)]
        return (f'bootloader {"locked" if locked != bytes(1) else "unlocked"}, '
                f'{name(STATES, state[0])}\n{"":24}key    {key.hex()}\n{"":24}digest {digest.hex()}')
    if tag == 709:
        packages, signers = der(der(inner)[0][2])
        lines = []
        for _, _, package in der(packages[2]):
            title, version = der(package)
            lines.append(f'{title[2].decode()}, version {int.from_bytes(version[2], "big")}')
        return f'\n{"":24}'.join(lines + ['signer ' + signer[2].hex() for signer in der(signers[2])])
    if constructed:
        return ', '.join(name(VALUES.get(tag, []), int.from_bytes(v[2], 'big')) for v in der(inner))
    if tag == 724:
        return inner.hex()
    if not inner:
        return 'yes'
    number = int.from_bytes(inner, 'big')
    if tag == 701:
        return time.strftime('%Y-%m-%d %H:%M:%S UTC', time.gmtime(number / 1000))
    if tag == 705:
        return f'{number // 10000}.{number // 100 % 100}.{number % 100}'
    return name(VALUES.get(tag, []), number)


def openssl(*arguments):
    """Output of a command of openssl."""
    done = subprocess.run(['openssl', *arguments], capture_output=True, text=True, check=False)
    return (done.stdout + done.stderr).strip()


def main():
    """Print the chain, the result of the verification, and the description of the key."""
    if len(sys.argv) != 2:
        sys.exit(__doc__.split('\n\n')[1])
    with open(sys.argv[1]) as file:
        chain = re.findall('-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----\n', file.read(), re.S)
    if not chain:
        sys.exit('attest: no certificate')
    with tempfile.TemporaryDirectory() as work:
        for number, certificate in enumerate(chain):
            with open(f'{work}/{number}', 'w') as file:
                file.write(certificate)
            print(f'{number + 1} ' + openssl('x509', '-in', f'{work}/{number}', '-noout', '-subject', '-enddate',
                                             '-dateopt', 'iso_8601').replace('\n', ', '))
        with open(f'{work}/all', 'w') as file:
            file.write(''.join(chain[1:]))
        result = openssl('verify', '-CAfile', f'{work}/{len(chain) - 1}', '-untrusted', f'{work}/all', f'{work}/0')
        print('signatures: ' + ('valid up to the last certificate' if result.endswith('OK') else 'WRONG'))
    leaf = base64.b64decode(''.join(chain[0].split('\n')[1:-2]))
    if OID not in leaf:
        sys.exit('attest: the first certificate has no attestation')
    extension = der(leaf[leaf.index(OID) + len(OID):])[0][2]
    fields = [value[2] for value in der(der(extension)[0][2])]
    version, level, km_version, km_level = [int.from_bytes(field, 'big') for field in fields[:4]]
    print(f'attestation version {version}, {LEVELS[level]}; KeyMint version {km_version}, {LEVELS[km_level]}')
    print(f'challenge: {fields[4].decode(errors="replace")}')
    for title, field in (('Keystore', fields[6]), ('the secure hardware', fields[7])):
        print(f'enforced by {title}:')
        for tag, _, content in der(field):
            print(f'    {TAGS.get(tag, f"tag {tag}"):20}{text(tag, content)}')


main()
