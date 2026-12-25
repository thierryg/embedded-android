#!/usr/bin/env python3
"""hals.py - which HALs does the running device declare, and are they really there?

Usage: hals.py [ADB_COMMAND]      default: adb. The device must accept "su root" (userdebug build).

Compares three lists: what the vendor manifest declares, what is registered in servicemanager,
and what the compatibility matrix of the framework knows. Uses the program "vintf" of the device.
"""
import re
import shlex
import subprocess
import sys

# "   DM        FCM         android.hardware.power.IPower/default (@7)"
NAME = re.compile(r'^ +(DM)? +(?:FM)? +(FCM)? +(?:DCM)? +([\w.]+)\.(I\w+)/(\S+) \(')


def ask(adb, command):
    """Run a command on the device."""
    return subprocess.run(adb + ['shell', command], capture_output=True, text=True, check=True).stdout


def main():
    """Print the report."""
    if sys.argv[1:] in (['-h'], ['--help']):
        raise SystemExit(__doc__)
    adb = shlex.split(sys.argv[1]) if len(sys.argv) > 1 else ['adb']
    registered = {line.split()[1].rstrip(':') for line in ask(adb, 'service list').splitlines()[1:]}
    declared, known = set(), set()
    for line in ask(adb, 'su root vintf').splitlines():
        if line.startswith('======== Device HAL Manifest'):
            break
        match = NAME.match(line)
        if not match:
            continue
        if match[2]:
            known.add(match[3])
        if match[1]:
            declared.add(f'{match[3]}.{match[4]}/{match[5]}')
    here = {name.rsplit('.', 1)[0] for name in declared}
    print(f'declared     {len(declared)} instances of {len(here)} packages')
    print(f'registered   {len(declared & registered)}')
    for name in sorted(declared - registered):
        print(f'  not there  {name}')
    absent = sorted(name.replace('android.hardware.', '') for name in known - here
                    if name.startswith('android.hardware.'))
    print(f'not declared {len(absent)} packages of the matrix: {" ".join(absent)}')


if __name__ == '__main__':
    main()
