# ackdiff.py - used by ackdiff.sh: stream the archive, keep the files that differ or are new.
# Used by: ch. 45b, number of files changed, new, removed.
"""Stream the ACK archive; keep the files that differ from upstream or are new; list the removed ones."""
import os, sys, tarfile
arc, up, out = sys.argv[1:4]
seen, same, changed, new = set(), 0, 0, 0
with tarfile.open(arc, 'r|gz') as t:
    for m in t:
        name = os.path.normpath(m.name)
        if name.startswith('/') or name.startswith('..'):
            continue
        if not m.isreg():
            seen.add(name); continue
        seen.add(name)
        data = t.extractfile(m).read()
        p = os.path.join(up, name)
        if os.path.isfile(p) and not os.path.islink(p):
            if open(p, 'rb').read() == data:
                same += 1; continue
            changed += 1
        else:
            new += 1
        d = os.path.join(out, 'files', name)
        os.makedirs(os.path.dirname(d), exist_ok=True)
        open(d, 'wb').write(data)
gone = [os.path.relpath(os.path.join(r, f), up) for r, _, fs in os.walk(up) for f in fs]
gone = sorted(g for g in gone if g not in seen)
open(os.path.join(out, 'removed'), 'w').write('\n'.join(gone) + '\n')
print('same', same, 'changed', changed, 'new', new, 'removed', len(gone))
