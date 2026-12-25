"""sum.py: summarize Java and Kotlin benchmark timings and allocated bytes for AOT, JIT and interpreter."""
import sys,collections,statistics
d=collections.defaultdict(list); b=collections.defaultdict(list); loads=[]
for l in open(sys.argv[1]):
    if l[0]=='#': loads.append(float(l.split()[3])); continue
    f=l.split()
    if len(f)!=6: print("odd line",l); continue
    j,m,la,w,ns,by=f; d[j,w,la,m].append(int(ns)); b[j,w,la,m].append(int(by))
print("load",min(loads),max(loads), "samples per cell", dict(collections.Counter(len(v) for v in d.values())))
for j in('kt-d8','kt-r8'):
    print(j)
    for w in('loop','keys','pipeline','pipeline-sequence','function','function-inline'):
        for la in('Java','Kotlin'):
            if (j,w,la,'aot') in d:
                print(f"{w:18}{la:7}", *(f"{m} {min(d[j,w,la,m])/1000:7.2f} (med {statistics.median(d[j,w,la,m])/1000:7.2f})" for m in('aot','jit','interp')), "bytes", *(int(statistics.median(b[j,w,la,m])) for m in('aot','jit','interp')))
