# 21b-first-round-stats.py FILE - medians and ranges of the lines of 21b-first-round.sh
import collections, statistics as st, sys
d=collections.defaultdict(list); m=collections.defaultdict(list); z={}
for l in open(sys.argv[1]):
    f=l.split()
    if len(f)==7 and f[0] in('none','p1','p2'): d[f[3],f[0]].append(int(f[4])); m[f[3],f[0]].append(int(f[5])); z[f[0]]=(f[1],f[2])
print(z)
for k in sorted(d): print(k,len(d[k]),'first',sorted(d[k]),'med',st.median(d[k]),'| later med',st.median(m[k]))
