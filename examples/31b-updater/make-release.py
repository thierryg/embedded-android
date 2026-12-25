#!/usr/bin/env python3
"""make-release.py - describe an OTA package for the updater: print release.json.

Usage: make-release.py PACKAGE URL [NAME=VALUE...]

PACKAGE  the file made by ota_from_target_files          URL  the address where devices will read it
NAME=VALUE replaces a field, for example version=17.4.2 notes="Security fixes" timestamp=1800000000

Everything comes from the package itself: META-INF/com/android/metadata (device, build, date, position
of payload.bin) and payload_properties.txt (hashes, that update_engine checks again).
"""
import json
import sys
import zipfile


# [snippet:describe]
def describe(package, url):
    """Return the fields of release.json, in a fixed order."""
    with zipfile.ZipFile(package) as archive:
        metadata = dict(line.split('=', 1) for line in
                        archive.read('META-INF/com/android/metadata').decode().splitlines() if '=' in line)
        headers = archive.read('payload_properties.txt').decode().split()
    # ota-streaming-property-files=payload.bin:4975:7506862,payload_properties.txt:...
    files = {name: (int(offset), int(size)) for name, offset, size in
             (item.split(':') for item in metadata['ota-streaming-property-files'].strip().split(','))}
    offset, size = files['payload.bin']
    return {
        'device': metadata['pre-device'],
        'version': metadata['post-build'].split(':')[1].split('/')[0],
        'build': metadata['post-build-incremental'],
        'timestamp': int(metadata['post-timestamp']),
        'securityPatch': metadata['post-security-patch-level'],
        'notes': '',
        'url': url,
        'offset': offset,
        'size': size,
        'headers': headers,
    }
# [/snippet]


def main():
    """Read the arguments and print the description."""
    if len(sys.argv) < 3:
        sys.exit(__doc__.split('\n\n')[1])
    fields = describe(sys.argv[1], sys.argv[2])
    for change in sys.argv[3:]:
        name, value = change.split('=', 1)
        if name not in fields:
            sys.exit(f'unknown field: {name}')
        fields[name] = int(value) if isinstance(fields[name], int) else value
    print(json.dumps(fields, indent=2, ensure_ascii=False))


if __name__ == '__main__':
    main()
