"""wrapc.py FILE... - rewrap the comment blocks and docstrings that have lines longer than 97."""
import re,sys,textwrap
for f in sys.argv[1:]:
    L=open(f).read().split('\n'); out=[]; i=0
    while i<len(L):
        m=re.match(r'^(\s*(?:# | \* |// )?)(\S.*)$',L[i])
        if len(L[i])>97 and m and (m[1].strip() or f.endswith('.py') or f.endswith('.md')) and not L[i].lstrip().startswith(('"""','if','problem','%')) :
            pre=m[1]; j=i; para=[]
            while j<len(L) and L[j].startswith(pre) and L[j][len(pre):len(pre)+1] not in ('',' ','#') and (j==i or len(L[j-1])>80): para.append(L[j][len(pre):]); j+=1
            out+= [pre+x for x in textwrap.wrap(' '.join(para),97-len(pre),break_long_words=False,break_on_hyphens=False)]; i=j
        else: out.append(L[i]); i+=1
    open(f,'w').write('\n'.join(out))
