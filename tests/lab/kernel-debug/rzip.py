# rzip.py - read a file inside a remote zip archive with range requests.
# Used by: ch. 52, download of the CTS; became 52-cts/zipget.py.
"""rzip.py URL list|get OUT PATTERN... - read a remote zip with range requests."""
import io,sys,urllib.request,zipfile,re,os
class R(io.RawIOBase):
    def __init__(s,u):
        s.u=u; s.p=0; r=urllib.request.urlopen(urllib.request.Request(u,method='HEAD')); s.n=int(r.headers['Content-Length']); s.b={}
    def seekable(s): return True
    def readable(s): return True
    def tell(s): return s.p
    def seek(s,o,w=0): s.p=o if w==0 else s.p+o if w==1 else s.n+o; return s.p
    def block(s,i):
        B=1<<22
        if i not in s.b:
            if len(s.b)>12: s.b.pop(next(iter(s.b)))
            a=i*B; r=urllib.request.Request(s.u,headers={'Range':f'bytes={a}-{min(a+B,s.n)-1}'}); s.b[i]=urllib.request.urlopen(r).read()
        return s.b[i]
    def readinto(s,buf):
        B=1<<22; n=min(len(buf),s.n-s.p)
        if n<=0: return 0
        i=s.p//B; o=s.p%B; d=s.block(i)[o:o+n]; buf[:len(d)]=d; s.p+=len(d); return len(d)
z=zipfile.ZipFile(io.BufferedReader(R(sys.argv[1]),1<<16))
if sys.argv[2]=='list':
    for i in z.infolist(): print(i.file_size,i.compress_size,i.filename)
else:
    out=sys.argv[3]
    for i in z.infolist():
        if any(re.search(p,i.filename) for p in sys.argv[4:]) and not i.is_dir() and '..' not in i.filename and not i.filename.startswith('/'):
            p=os.path.join(out,i.filename); os.makedirs(os.path.dirname(p),exist_ok=True)
            with z.open(i) as f, open(p,'wb') as g:
                while d:=f.read(1<<20): g.write(d)
            if (i.external_attr>>16)&0o111: os.chmod(p,0o755)
