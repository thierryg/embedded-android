"""cover.py: computer: check that chapter 29 names every service of the device."""
import os
HOME = os.path.expanduser('~'); REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../..'))
LAB = os.environ.get('LAB', HOME + '/android-lab')
import re
t=open(REPO + '/book/chapters/29-services-catalog.md').read()
t2=t.replace('` `','')
codes=set(re.findall(r'`([^`\n]+)`',t2))
names=[l.split('|')[0] for l in open(LAB + '/e/device.map')]
miss=[]
for n in names:
    ok = n in codes
    if n.startswith('android.hardware.'):
        s=n[len('android.hardware.'):]; b,inst=s.split('/',1)
        ok = s in codes or (b in codes and inst=='default') or (any(c.startswith(b+'/') for c in codes) and '/'+inst in codes)
    if n.startswith('android.security.') and not ok: ok = n.split('.')[-1] in codes
    if not ok: miss.append(n)
print(len(names),'names; missing',miss)
