#!/usr/bin/env python3
"""triage.py - what happened on this device? A one-page answer from a bugreport or a log.

Usage: triage.py [FILE]          FILE: bugreport-*.zip, its text, or "logcat -d -b all"

It prints the identity of the device, the period that each log buffer covers, the crashes, the applications
that did not respond, the exceptions of the system, and why processes were killed.
"""
import collections
import io
import re
import sys
import zipfile

LINE = re.compile(r'^(\d\d-\d\d \d\d:\d\d:\d\d)\.\d+ +(?:\S+ +)?(\d+) +\d+ [VDIWEF] (\S+) *: (.*)$')
SECTION = re.compile(r'^------ (SYSTEM|EVENT|RADIO|KERNEL) LOG ')


def lines(path):
    """Yield the lines of the text, taken from the archive when the file is a zip."""
    if path and zipfile.is_zipfile(path):
        with zipfile.ZipFile(path) as archive:
            name = archive.read('main_entry.txt').decode().strip()
            with archive.open(name) as member:
                yield from io.TextIOWrapper(member, encoding='utf-8', errors='replace')
    elif path:
        with open(path, encoding='utf-8', errors='replace') as text:
            yield from text
    else:
        sys.stdin.reconfigure(errors='replace')
        yield from sys.stdin


def neutral(text):
    """Remove what changes at each occurrence, so that equal causes are counted together."""
    text = re.sub(r'0x[0-9a-f]+', '0x..', text)
    text = re.sub(r'pid [0-9]+', 'pid N', text)
    return text[:110]


# [snippet:events]
def event(tag, message, counts):
    """Count one event of the activity manager. The format is in EventLogTags.logtags."""
    fields = message.strip('[]').split(',')
    if tag == 'am_crash':                       # user, pid, process, flags, exception, message...
        counts['java'][f'{fields[2]}: {fields[4]}: {neutral(fields[5])}'] += 1
    elif tag == 'am_anr':                       # user, pid, package, flags, reason
        counts['anr'][f'{fields[2]}: {neutral(",".join(fields[4:]))}'] += 1
    elif tag == 'am_kill':                      # user, pid, process, adjustment, reason, memory
        reason = ','.join(fields[4:-1]).replace(fields[2].split(':')[0], '...')
        counts['kill'][neutral(reason)] += 1
    elif tag == 'am_wtf':                       # user, pid, process, flags, tag, message
        counts['wtf'][f'{fields[2]}: {fields[4]}'] += 1
    elif tag == 'watchdog':
        counts['watchdog'][neutral(message)] += 1
# [/snippet]


def main():
    """Read the text once and print the page."""
    if len(sys.argv) > 2 or sys.argv[1:2] == ['-h']:
        sys.exit(__doc__)
    counts = collections.defaultdict(collections.Counter)
    facts, windows, crashes, seen, last = {}, {}, {}, set(), '?'
    active, buffer = True, None
    for line in lines(sys.argv[1] if len(sys.argv) == 2 else None):
        line = line.rstrip('\n')
        start = SECTION.match(line)
        if start:                               # a report repeats the system log at its end
            active = start[1] not in seen
            seen.add(start[1])
        if active and line.startswith('--------- beginning of '):
            buffer = line.split()[-1]
        for key, pattern in (('build', r'^Build: (.*)'), ('uptime', r'^Uptime: (up .*)'),
                             ('boot', r'^\[ro.boot.bootreason\]: \[(.*)\]'),
                             ('total', r'^MemTotal: +(\d+)'), ('available', r'^MemAvailable: +(\d+)')):
            found = re.match(pattern, line)
            if found:
                facts.setdefault(key, found[1])
        match = LINE.match(line)
        if not match or not active:
            continue
        time, pid, tag, message = match.groups()
        if buffer:                              # the first line of this buffer
            windows.setdefault(buffer, time)
            buffer = None
        last = time
        if tag == 'DEBUG':
            found = re.match(r'(Cmdline|signal|Abort message|Cause):? (.*)', message)
            if found and found[1] == 'Cmdline':
                crashes[pid] = [found[2], '']
            elif found and pid in crashes:
                crashes[pid][1] = found[2]      # the last of the three is the most precise
        else:
            event(tag, message, counts)
    for command, cause in crashes.values():
        counts['native'][f'{command}: {neutral(cause)}'] += 1

    if 'build' in facts:
        print(f'device    {facts["build"]}')
        print(f'boot      {facts.get("boot", "?")}; {re.sub(" +", " ", facts.get("uptime", "?"))}')
        print(f'memory    {int(facts.get("available", 0)) // 1024} MB available '
              f'of {int(facts.get("total", 0)) // 1024}')
    for name, first in sorted(windows.items(), key=lambda item: (item[1], item[0])):
        print(f'period    {first} to {last}  {name}')
    for kind in ('watchdog', 'native', 'java', 'anr', 'wtf', 'kill'):
        rows = sorted(counts[kind].items(), key=lambda item: (-item[1], item[0]))
        for number, (text, count) in enumerate(rows[:8]):
            print(f'{kind if number == 0 else "":8}  {count:3} x {text}')
        if len(rows) > 8:
            print(f'          ... and {len(rows) - 8} others')
        if not rows:
            print(f'{kind:8}  none')


if __name__ == '__main__':
    main()
