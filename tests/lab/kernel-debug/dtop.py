# dtop.py - largest changes of the list made by dstat.py.
# Used by: ch. 45b, table of the directories.
import os
HOME = os.path.expanduser('~'); REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../..'))
LAB = os.environ.get('LAB', HOME + '/android-lab')
import json, os, sys
rows=json.load(open(LAB + '' + '/w/h/dstat.json'))
ch=[(a+r,a,r,n) for n,w,a,r in rows if not w and not n.startswith(('gki/','Documentation'))]
ch.sort(reverse=True)
print(' | '.join(f'{n} +{a}-{r}' for s,a,r,n in ch[:150]))
