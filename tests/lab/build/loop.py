"""Run dv.sh until no makefile is missing, fetching one file at a time."""
import os
HOME = os.path.expanduser('~'); REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../..'))
LAB = os.environ.get('LAB', HOME + '/android-lab')
import subprocess,re,os,sys,base64
S=LAB + ''; T=S+'/w/build/product-tree/'
man=open(S+'/w/cf/manifest_17174557.xml').read(); P={}
for m in re.finditer(r'<project ([^>]*?)/?>',man):
    a=dict(re.findall(r'(\S+?)="([^"]*)"',m.group(1))); P[a.get('path',a['name'])]=(a['name'],a['revision'])
def fetch(f):
    q=f
    while q and q not in P: q=os.path.dirname(q)
    if not q: return False
    n,r=P[q]; g=f.replace('Virtualization/apex/','Virtualization/build/apex/'); u=f'https://android.googlesource.com/{n}/+/{r}/{g[len(q)+1:]}?format=TEXT'
    x=subprocess.run(['curl','-fsSL','--retry','3',u],capture_output=True)
    if x.returncode: return False
    os.makedirs(os.path.dirname(T+f),exist_ok=True); open(T+f,'wb').write(base64.b64decode(x.stdout)); return True
for i in range(60):
    r=subprocess.run([S+'/b/sh/dv.sh']+sys.argv[1:],capture_output=True,text=True); o=r.stdout+r.stderr
    m=re.search(r'\*\*\*\s+(\S+) does not exist',o) or re.search(r'\*\*\*\s+(\S+\.mk): No such file',o) or re.search(r": (\S+\.mk): No such file or directory",o)
    if not m: print(o[-2500:]); break
    f=m.group(1); ok=fetch(f); print('fetch',f,ok,flush=True)
    if not ok: print(o[-1500:]); break
