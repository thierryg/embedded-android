"""trees.py: fetch AOSP projects without contents and count source files per programming language."""
import os
HOME = os.path.expanduser('~'); REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../..'))
LAB = os.environ.get('LAB', HOME + '/android-lab')
import re,subprocess,collections,sys,concurrent.futures as f
S=LAB + ""
m=open(S+"/w/cf/manifest_17174557.xml").read()
P={}
for t in re.findall(r"<project ([^>]*)>",m):
    a=dict(re.findall(r'(\w[\w-]*)="([^"]*)"',t)); P[a.get("path",a["name"])]=(a["name"],a.get("revision"))
want=sys.argv[1:]
ext={"java":"Java","kt":"Kotlin","c":"C","cc":"C++","cpp":"C++","cxx":"C++","rs":"Rust","go":"Go","py":"Python","aidl":"AIDL","sh":"Shell","bp":"bp","js":"JS","ts":"JS"}
def one(p):
    n,r=P[p]; d=f"{S}/M/trees/"+p.replace("/","_")
    subprocess.run(["git","init","-q","--bare",d],check=True)
    q=subprocess.run(["git","-C",d,"fetch","-q","--depth=1","--filter=blob:none","https://android.googlesource.com/"+n,r],capture_output=True,text=True)
    if q.returncode: return p,q.stderr[-120:]
    fs=subprocess.run(["git","-C",d,"ls-tree","-r","--name-only","FETCH_HEAD"],capture_output=True,text=True).stdout.split("\n")
    c=collections.Counter(ext.get(x.rsplit(".",1)[-1]) for x in fs if "/test" not in x.lower() and not x.lower().startswith("test"))
    c.pop(None,None); return p,dict(c)
with f.ThreadPoolExecutor(3) as ex:
    for p,c in ex.map(one,want): print(p,c)
