# dstat.py - lines added and removed by directory, from the result of ackdiff.sh.
# Used by: ch. 45b, table of the directories.
"""Lines added and removed between Linux 6.18.32 and the ACK, by directory."""
import os
HOME = os.path.expanduser('~'); REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../..'))
LAB = os.environ.get('LAB', HOME + '/android-lab')
import os, sys, difflib, collections, subprocess
H = LAB + '' + '/w/h'
up, files = H + '/up618/linux-6.18.32', H + '/ackdiff/files'
rows = []
for r, _, fs in os.walk(files):
    for f in fs:
        p = os.path.join(r, f); n = os.path.relpath(p, files); u = os.path.join(up, n)
        old = u if os.path.isfile(u) else '/dev/null'
        o = subprocess.run(['git', 'diff', '--no-index', '--numstat', old, p], capture_output=True, text=True).stdout.split('\t')
        a, d = (int(x) if x.isdigit() else 0 for x in o[:2]) if len(o) > 2 else (0, 0)
        rows.append((n, old == '/dev/null', a, d))
import json; json.dump(rows, open(H + '/dstat.json', 'w'))
