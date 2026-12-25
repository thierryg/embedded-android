"""deps.py: list the Python standard modules that an embedded interpreter needs at startup, from imports."""
import ast,os,sys
L=sys.argv[1]; todo=["_android_support","encodings","encodings.aliases","encodings.utf_8","encodings.latin_1","encodings.ascii"]; seen={}
frozen={"abc","codecs","io","_collections_abc","_sitebuiltins","genericpath","ntpath","posixpath","os","site","stat","importlib","importlib.util","importlib.machinery","runpy","linecache"}
while todo:
    m=todo.pop()
    if m in seen: continue
    p=os.path.join(L,*m.split("."))
    f=p+".py" if os.path.exists(p+".py") else os.path.join(p,"__init__.py")
    if not os.path.exists(f): seen[m]=None; continue
    seen[m]=f
    if m in frozen: continue
    for n in ast.parse(open(f).read()).body:
        if isinstance(n,ast.Try): body=n.body
        else: body=[n]
        for s in body:
            if isinstance(s,ast.Import): todo+= [a.name for a in s.names]
            elif isinstance(s,ast.ImportFrom) and s.level==0: todo.append(s.module)
            elif isinstance(s,ast.ImportFrom) and s.level: todo+=[m.split(".")[0]+"."+(s.module or a.name) for a in s.names]
print("frozen/py:",sorted(k for k in seen if seen[k] and k not in frozen)); print("builtin:",sorted(k for k in seen if not seen[k]))
