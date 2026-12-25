#!/usr/bin/env python3
"""ota-audit.py - is everything that an update needs enabled?

Usage: ota-audit.py device             examine the running device (userdebug: it needs root)
       ota-audit.py facts FILE         the same, with the saved output of ota-facts.sh
       ota-audit.py product DIRECTORY  examine the makefiles and fstab files of a product

The rules are in ota-audit.rules. The exit status is 1 if something is missing.
ota-audit.sh is the same program in bash.
"""
import pathlib
import re
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent


def rules(kind):
    """Yield the rules of one kind: level, group, fact, pattern, what, cause."""
    for line in (HERE / 'ota-audit.rules').read_text().splitlines():
        if line and not line.startswith('#'):
            fields = line.split(' | ')
            if fields[0] == kind:
                yield fields[1:]


def device_facts():
    """Run ota-facts.sh on the device."""
    script = '. ./../lib.sh; push ota-facts.sh aa-ota-facts; sh_root "sh $T/aa-ota-facts 2>/dev/null; rm $T/aa-ota-facts"'
    return subprocess.run(['bash', '-c', script], cwd=HERE, capture_output=True, text=True).stdout


def product_text(directory):
    """Join the makefiles and fstab files of a product, without their comments."""
    files = sorted(f for f in pathlib.Path(directory).rglob('*')
                   if f.is_file() and (f.suffix == '.mk' or f.name.startswith('fstab')))
    lines = (line for f in files for line in f.read_text(errors='replace').splitlines())
    return [line for line in lines if not re.match(r'\s*#', line)]


def report(results):
    """Print the results, and return the exit status."""
    count = {'OK': 0, 'WARNING': 0, 'MISSING': 0}
    for status, group, what, value, cause in results:
        count[status] += 1
        print(f'{status:<8} {group:<9} {what}{": " + value if value else ""}')
        if status != 'OK':
            print(f'{"":<18} -> {cause}')
    print(f'{count["OK"]} ok, {count["WARNING"]} warnings, {count["MISSING"]} missing')
    return 1 if count['MISSING'] else 0


def audit_device(text):
    """Compare the facts of a device with the rules."""
    facts = dict(line.split('=', 1) for line in text.splitlines() if '=' in line)
    if not facts:
        sys.exit('ota-audit: no answer from the device')
    for level, group, fact, pattern, what, cause in rules('device'):
        value = facts.get(fact, '').strip()
        yield 'OK' if re.search(pattern, value) else level, group, what, value, cause


def audit_product(directory):
    """Search the text of the product for each rule."""
    lines = product_text(directory)
    if not lines:
        sys.exit(f'ota-audit: no makefile in {directory}')
    for level, group, _, pattern, what, cause in rules('product'):
        found = any(re.search(pattern, line) for line in lines)
        yield 'OK' if found else level, group, what, '', cause


if __name__ == '__main__':
    match sys.argv[1:]:
        case ['device']:
            sys.exit(report(audit_device(device_facts())))
        case ['facts', file]:
            sys.exit(report(audit_device(pathlib.Path(file).read_text())))
        case ['product', directory]:
            sys.exit(report(audit_product(directory)))
        case _:
            sys.exit(__doc__)
