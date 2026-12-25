#!/usr/bin/env python3
"""kconfig_check.py - compare the configuration of a kernel with the requirements of Android.

Usage: kconfig_check.py CONFIG BASE.config [CONDITIONAL.xml]
       CONFIG   the .config of a build, or /proc/config.gz of a device (compressed or not)
       BASE     android-base.config of a directory of kernel/configs in AOSP
       CONDITIONAL   android-base-conditional.xml of the same directory

The rules are those of libvintf: a required value must be equal ("m" does not satisfy "y"),
and an option that must be off may be absent. The groups of the XML file apply only when
their conditions are true. The exit status is 1 if a requirement is not satisfied.
"""
import gzip
import re
import sys
import xml.etree.ElementTree as xml


def read_config(path):
    """Return {option: value} of a configuration; the options that are not set give 'n'."""
    data = open(path, 'rb').read()
    text = (gzip.decompress(data) if data[:2] == b'\x1f\x8b' else data).decode()
    options = {}
    for line in text.splitlines():
        if found := re.match(r'(CONFIG_\w+)=(.*)', line):
            options[found[1]] = found[2]
        elif found := re.match(r'# (CONFIG_\w+) is not set', line):
            options[found[1]] = 'n'
    return options


# [snippet:rules]
def pairs(node):
    """Return the (option, value) pairs directly below an XML node."""
    return [(c.findtext('key'), c.findtext('value')) for c in node.findall('config')]


def requirements(config, base, conditional):
    """Yield (option, required value): the base, then the groups whose conditions are true."""
    yield from read_config(base).items()
    if not conditional:
        return
    # The file has several roots: it is a fragment, included in a larger file by the build.
    root = xml.fromstring('<r>' + open(conditional).read() + '</r>')
    for group in root.findall('group'):
        if all(config.get(key, 'n') == value for key, value in pairs(group.find('conditions'))):
            yield from pairs(group)
# [/snippet]


def main():
    """Print the requirements that are not satisfied, then a summary."""
    if len(sys.argv) not in (3, 4):
        sys.exit(__doc__)
    config = read_config(sys.argv[1])
    checked = failed = 0
    for option, wanted in requirements(config, sys.argv[2], (sys.argv + [None])[3]):
        checked += 1
        value = config.get(option, '(unknown option)')
        if value != wanted and not (wanted == 'n' and option not in config):
            failed += 1
            print(f'{option}: required {wanted}, found {value}')
    print(f'{checked} requirements, {failed} not satisfied')
    return failed > 0


if __name__ == '__main__':
    sys.exit(main())
