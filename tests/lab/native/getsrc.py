"""Fetch directories of AOSP at the revisions of a build manifest (gitiles archives)."""
import sys,re,os,subprocess,concurrent.futures as cf
S=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
man=open(S+'/w/cf/manifest_17174557.xml').read()
P={}
for m in re.finditer(r'<project ([^>]*?)/?>',man):
    a=dict(re.findall(r'(\S+?)="([^"]*)"',m.group(1)))
    P[a.get('path',a['name'])]=(a['name'],a['revision'])
def get(p):
    q=p
    while q and q not in P: q=os.path.dirname(q)
    if not q: return p+': no project'
    name,rev=P[q]; sub=p[len(q):].strip('/')
    d=S+'/w/aosp/'+p
    if os.path.isdir(d) and os.listdir(d): return None
    os.makedirs(d,exist_ok=True)
    u=f'https://android.googlesource.com/{name}/+archive/{rev}'+('/'+sub if sub else '')+'.tar.gz'
    for i in range(4):
        r=subprocess.run(['bash','-c','curl -sSfL --retry 2 -m 500 "$1" | tar -xz -C "$2" --no-same-owner',"x",u,d],capture_output=True,text=True)
        if r.returncode==0 and os.listdir(d): return None
        import time; time.sleep(4*(i+1))
    return p+': '+r.stderr.strip()[-150:]
if __name__=='__main__':
    with cf.ThreadPoolExecutor(5) as ex:
        for r in ex.map(get,sys.argv[1:]):
            if r: print(r,flush=True)
