"""count.py: count the system calls that the bionic seccomp policy allows to applications, from its lists."""
import os
HOME = os.path.expanduser('~'); REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../..'))
LAB = os.environ.get('LAB', HOME + '/android-lab')
import re,sys
d=LAB + '/w/aosp/bionic/libc/'
def names(f,arch='x86_64'):
    s=set()
    for l in open(d+f):
        l=l.split('#')[0].strip()
        if not l: continue
        m=re.match(r'(?:\w[\w \*]*?\s+)?(\w+)(?::(\w+))?(?::\d+)?\s*(?:\|[\w,|]+)?\s*\([^)]*\)\s+(\S+)',l)
        if not m: print('??',l); continue
        a=m.group(3).split(',')
        if 'all' in a or arch in a or 'lp64' in a: s.add(m.group(2) or m.group(1))
    return s
base=names('SYSCALLS.TXT')
bl=names('SECCOMP_BLOCKLIST_APP.TXT')|names('SECCOMP_BLOCKLIST_COMMON.TXT')
al=names('SECCOMP_ALLOWLIST_APP.TXT')|names('SECCOMP_ALLOWLIST_COMMON.TXT')
app=(base-bl)|al
print(len(base),len(bl),len(al),len(app)); print(sorted(bl))
