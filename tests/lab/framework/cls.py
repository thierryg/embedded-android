"""cls.py: computer: find in the sources the class that publishes each system service."""
import os
HOME = os.path.expanduser('~'); REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../..'))
LAB = os.environ.get('LAB', HOME + '/android-lab')
import re,os,sys
S=LAB + ''
A=S+'/w/aosp'
const={}
files=[]
for root in ['frameworks/base/services','frameworks/base/core/java','frameworks/base/apex','packages/modules','frameworks/base/telephony','frameworks/base/media','frameworks/base/packages','frameworks/base/nfc','frameworks/base/location']:
    for d,ds,fs in os.walk(A+'/'+root):
        if '/tests' in d or '/test/' in d or 'javatests' in d: continue
        for f in fs:
            if f.endswith('.java') or f.endswith('.kt'): files.append(d+'/'+f)
texts={}
for f in files:
    t=open(f,errors='replace').read(); 
    for m in re.finditer(r'String\s+([A-Z][A-Z0-9_]*(?:SERVICE|NAME|MANAGER|RANGING|DETECTOR|[A-Z]+))\s*=\s*"([a-zA-Z0-9_.]+)"\s*;',t):
        const.setdefault(m[1],set()).add((m[2],f))
    if 'publishBinderService' in t or 'addService(' in t or 'publishBinderServiceIfNotExists' in t: texts[f]=t
names={}
for l in open(S+'/e/map.txt'):
    n,i,p=l.rstrip('\n').split('|'); names[n]=(i,p)
found={}
for f,t in texts.items():
    for m in re.finditer(r'(?:publishBinderService(?:IfNotExists)?|ServiceManager\s*\.addService|[^.\w]addService)\(\s*([A-Za-z_.]+|"[^"]+")\s*,\s*([^;]{0,80})',t):
        k=m[1]
        if k.startswith('"'): vs={k[1:-1]}
        else:
            c=k.split('.')[-1]; vs={v for v,ff in const.get(c,()) if ff==f or 'Context' in ff or ff.split('/')[-1].split('.')[0] in k or True}
        for v in vs:
            if v in names: found.setdefault(v,set()).add(f.replace(A+'/','').split('/')[-1])
miss=[]
for n,(i,p) in names.items():
    if p!='system_server': continue
    print(n,'|',i.split('.')[-1],'|',' '.join(sorted(found.get(n,['?'])))[:150])
