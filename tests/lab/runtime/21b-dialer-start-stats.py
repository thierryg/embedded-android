# 21b-dialer-start-stats.py FILE - medians, ranges and ratios per round of the lines of 21b-dialer-start.sh
import collections, statistics as st, sys
rows=[l.split() for l in open(sys.argv[1]) if l.count('status=')]
d=collections.defaultdict(list)
for r,f,s,w,c in rows:
    assert s=='status='+f,(r,f,s); d[f].append((int(r),int(w),int(c)*10))
for f in ('verify','speed-profile','speed'):
    w=sorted(x[1] for x in d[f]); c=sorted(x[2] for x in d[f]); q=lambda v:(v[len(v)//4],st.median(v),v[3*len(v)//4])
    print(f,len(w),'wall min/med/max',w[0],st.median(w),w[-1],'IQR',q(w),'| cpu',c[0],st.median(c),c[-1],'IQR',q(c))
# paired by round: median of the round per filter
for k,name in ((1,'wall'),(2,'cpu')):
    for f in ('speed-profile','speed'):
        diff=[]
        for r in range(1,9):
            v=st.mean(x[k] for x in d['verify'] if x[0]==r); a=st.mean(x[k] for x in d[f] if x[0]==r); diff.append(round(a/v,2))
        print(name,f,'ratio to verify per round',diff,'median',st.median(diff),'rounds below 1:',sum(x<1 for x in diff))
