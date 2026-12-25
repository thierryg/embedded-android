#!/usr/bin/env python3
"""ack_diff.py - what Android changed in one directory of Linux.

Usage: ack_diff.py [-n] DIRECTORY...      for example: ack_diff.py mm drivers/android

Both trees come from android.googlesource.com, which also has the stable releases of Linux: only
the directory is downloaded, never the history. For each directory: files changed, new and
removed, lines added and removed. With -n, one line for each file.
"""
import io
import pathlib
import subprocess
import sys
import tarfile
import tempfile
import time
import urllib.error
import urllib.request

LINUX = '52386a7b1beb0a7cb5a304935f73c157109c09ad'      # Linux 6.18.32
ANDROID = '7db742ad9d16a7d148b90d8d776f0dcf046bd2c0'    # the kernel of the device
URL = 'https://android.googlesource.com/kernel/common/+archive'


def fetch(commit, directory, target):
    """Unpack one directory of one commit."""
    for wait in (5, 20, 60, 0):
        try:
            with urllib.request.urlopen(f'{URL}/{commit}/{directory}.tar.gz') as answer:
                data = answer.read()
            break
        except urllib.error.HTTPError as error:         # 429: too many requests
            if not wait or error.code == 404:
                raise SystemExit(f'{directory}: {error}') from error
            time.sleep(wait)
    with tarfile.open(fileobj=io.BytesIO(data)) as archive:
        archive.extractall(target, filter='data')


# [snippet:compare]
def compare(directory):
    """Yield (status, added, removed, name) for each file that differs between old/ and new/."""
    command = ['git', 'diff', '--no-index', '--no-renames']
    states = subprocess.run(command + ['--name-status', 'old', 'new'], cwd=directory,
                            capture_output=True, text=True).stdout.splitlines()
    counts = subprocess.run(command + ['--numstat', 'old', 'new'], cwd=directory,
                            capture_output=True, text=True).stdout.splitlines()
    for state, count in zip(states, counts):            # git prints both in the same order
        added, removed, _ = count.split('\t')
        yield state[0], int(added), int(removed), state.split('\t')[1].split('/', 1)[1]
# [/snippet]


def main():
    """Read the command line, print the result."""
    names = [name for name in sys.argv[1:] if name != '-n']
    if not names or any(name.startswith('-') for name in names):
        raise SystemExit(__doc__)
    if '-n' not in sys.argv:
        print(f'{"directory":26}{"changed":>8}{"new":>6}{"gone":>6}{"added":>9}{"removed":>9}')
    for name in names:
        with tempfile.TemporaryDirectory() as work:
            fetch(LINUX, name, pathlib.Path(work, 'old'))
            fetch(ANDROID, name, pathlib.Path(work, 'new'))
            rows = list(compare(work))
        if '-n' in sys.argv:
            for state, added, removed, path in rows:
                print(f'{state} {added:7}{removed:7}  {name}/{path}')
            continue
        states = [row[0] for row in rows]
        print(f'{name:26}{states.count("M"):8}{states.count("A"):6}{states.count("D"):6}'
              f'{sum(row[1] for row in rows):9}{sum(row[2] for row in rows):9}')


if __name__ == '__main__':
    main()
