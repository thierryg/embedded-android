# tools.py - main tool of every step of a verbose.log.gz
import gzip,re,collections
pat=re.compile(r'^\[(\d+)/(\d+)\] (.*)')
plumb={'rm','mkdir','cp','ln','touch','cmp','mv','echo','cat','export','if','cd','test','(','{','toybox','true','set','diff','sort','sed','grep','find','awk','chmod','[','for','do','done','fi','then','pwd','realpath','else','TOP','tee','printf','unset','source','.','bash','sh','while','dirname','md5sum','paste','tr','xargs','head','comm','date'}
c=collections.Counter(); ex={}
def main(cmd):
    jar=re.search(r'-jar (\S+)|bin/java .*?-cp (\S+) (\S+)|java .*?-cp (\S+)',cmd)
    found=None
    for part in re.split(r'&&|\|\||;|\||\$\(|\bthen\b|\bdo\b',cmd):
        words=part.split()
        while words and (re.match(r'^[A-Za-z_][A-Za-z0-9_]*=',words[0]) or words[0] in ('!','if','(','{','exec','time')): words.pop(0)
        if not words: continue
        t=words[0].strip('"\'(){}').split('/')[-1]
        if t=='toybox' and len(words)>1: t=words[1]
        if t=='clang++' or t=='clang':
            return t+(' -c' if ' -c ' in part else ' link')
        if t=='java':
            m=re.search(r'-jar (\S+)',part)
            if m: return 'java -jar '+m[1].split('/')[-1]
            m=re.search(r'-cp \S+ (\S+)',part)
            if m: return 'java '+m[1]
            return 'java'
        if t not in plumb and not t.startswith('-') and re.match(r'^[A-Za-z0-9_.+-]+$',t): return t
        found=found or t
    return 'plumbing: '+str(found)
tot=0
for line in gzip.open('verbose.log.gz','rt',errors='replace'):
    m=pat.match(line)
    if not m: continue
    tot+=1
    t=main(m[3]); c[t]+=1; ex.setdefault(t,m[3][:200])
print(tot)
for k,v in c.most_common(75): print(v,k)
import json; json.dump(dict(c),open('tools.json','w'))
