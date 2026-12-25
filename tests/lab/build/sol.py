"""sol.py: computer: answers of chapter 5: projects, duplicates, and groups in the manifest of the build."""
import os
HOME = os.path.expanduser('~'); REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../..'))
LAB = os.environ.get('LAB', HOME + '/android-lab')
import re, collections, hashlib, sys, time, struct
S=LAB + ""
t=open(S+"/w/cf/manifest_17174557.xml").read()
P=[dict(re.findall(r'(\S+?)="([^"]*)"',m)) for m in re.findall(r'<project ([^>]*?)/?>',t)]
print(len(P)); c=collections.Counter(p['name'] for p in P)
for n,k in c.items():
    if k>1: print(n,[p.get('path') for p in P if p['name']==n],[p['revision'][:10] for p in P if p['name']==n])
print([ (p['name'],p['revision']) for p in P if p.get('path')=='frameworks/native'])
print(sum('trusty' in re.split('[, ]',p.get('groups','')) for p in P))
