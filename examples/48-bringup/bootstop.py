#!/usr/bin/env python3
"""bootstop.py - where did the start of Android stop, and which process prevents it from going on?

Usage: adb logcat -d -b all | bootstop.py        or: bootstop.py LOG...

The answer has five parts: the last milestone (events boot_progress_*), the number of restarts of
the zygote, the exceptions that kill the system server, the native crashes with their abort
message, and the services for which somebody waited.
"""
import re
import sys
from collections import Counter

# [snippet:milestones]
# The events of a boot, in order, and what the system does between this one and the next.
MILESTONES = [
    ('boot_progress_start', 'the zygote starts the virtual machine'),
    ('boot_progress_preload_start', 'the zygote loads the classes'),
    ('boot_progress_preload_end', 'the zygote starts the system server'),
    ('boot_progress_system_run', 'first services: installd, activity, power, display'),
    ('boot_progress_pms_start', 'the package manager reads its settings'),
    ('boot_progress_pms_system_scan_start', 'packages of the system partitions'),
    ('boot_progress_pms_data_scan_start', 'packages of /data'),
    ('boot_progress_pms_scan_end', 'permissions, dexopt state'),
    ('boot_progress_pms_ready', 'the other services: battery, window, input, network...'),
    ('boot_progress_ams_ready', 'SystemUI and the launcher start, first frame'),
    ('boot_progress_enable_screen', 'end: sys.boot_completed'),
]
# [/snippet]
LINE = re.compile(r'^\d\d-\d\d [\d:.]+ +\d+ +\d+ \w (.*)$')


def short(name):
    """java.util.NoSuchElementException -> NoSuchElementException."""
    return re.sub(r'^(?:\w+\.)+(\w+)', r'\1', name)


def table(title, counter, none='none'):
    """Print the three most frequent entries of a counter."""
    rows = sorted(counter.items(), key=lambda row: (-row[1], row[0]))[:3]
    for text, count in rows:
        print(f'{title:16}{count} x {text[:240]}')
        title = ''
    if not rows:
        print(f'{title:16}{none}')


def diagnose(lines):
    """Read a log in the threadtime format and print the report."""
    first, zygote = {}, 0
    java, native, waits = Counter(), Counter(), Counter()
    fatal = process = where = None
    for line in lines:
        match = LINE.match(line.rstrip('\n'))
        if not match:
            continue
        text = match[1]
        if text.startswith('boot_progress_'):
            name, value = text.split(': ')
            first.setdefault(name, int(value))
        elif text.startswith("init    : Service 'zygote'") and 'received' in text:
            zygote += 1
        elif text.startswith('AndroidRuntime: '):
            text = text[16:]
            if text.startswith('*** FATAL EXCEPTION IN SYSTEM PROCESS'):
                fatal = ''
            elif fatal == '' and not text.startswith('\tat'):
                fatal = short(text)                     # kept until its last cause is known
                java[fatal] += 1
            elif fatal and text.startswith('Caused by: '):
                java[fatal] -= 1
                fatal = fatal.split('  <- ')[0] + '  <- ' + short(text[11:])
                java[fatal] += 1
        elif text.startswith('DEBUG   : '):
            text = text[10:]
            if text.startswith('Cmdline: '):
                process, where = text[9:], None
            elif process and text.startswith('Abort message: '):
                native[f'{process}: {text[16:].rstrip(chr(39))}'] += 1
                process = None
            elif process and ' #00 ' in text:           # no message: the first function instead
                function = re.search(r'\((.*)\+\d+\)', text)
                native[f'{process}: in {function[1] if function else "?"}'] += 1
                process = None
        elif 'Waited one second for ' in text:
            waits[text.split('Waited one second for ')[1].split(' (')[0]] += 1
    reached = [i for i, (name, _) in enumerate(MILESTONES) if name in first]
    if reached:
        name, meaning = MILESTONES[reached[-1]]
        print(f'last milestone  {name}, {first[name] / 1000:.1f} s after the start of the kernel')
        print(f'then            {meaning}')
    else:
        print('last milestone  none: the zygote did not start, read the kernel log and init')
    print(f'zygote          killed {zygote} times')
    table('system server', +java)
    table('native crashes', native)
    table('waits', waits)


def main():
    """Read the files of the command line, or the standard input."""
    if any(name in ('-h', '--help') for name in sys.argv[1:]):
        raise SystemExit(__doc__)
    for name in sys.argv[1:] or ['-']:
        if len(sys.argv) > 2:
            print(f'== {name}')
        if name == '-':
            diagnose(sys.stdin)
        else:
            with open(name, encoding='utf-8', errors='replace') as log:
                diagnose(log)


if __name__ == '__main__':
    main()
