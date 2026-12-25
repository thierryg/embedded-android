# excerpt.py - make the short bugreport of the tests from a complete one.
# Used by: 49-triage, data/bugreport.txt.
import re,sys
keep=re.compile(r'^------ (SYSTEM|EVENT|RADIO|KERNEL) LOG|^Build: |^Uptime: up|^\[ro.boot.bootreason')
ev=re.compile(r'^\d\d-\d\d [0-9:.]+ .*? (DEBUG +: (Cmdline|signal|Abort message|Cause)|(am_crash|am_anr|am_kill|am_wtf|watchdog) *:)')
mem=set(); first=False; last=None
for l in open(sys.argv[1],encoding='utf-8',errors='replace'):
    l=l.rstrip('\n')
    if l.startswith('--------- beginning of '): print(l); first=True; continue
    islog=re.match(r'^\d\d-\d\d \d\d:\d\d:',l)
    if first and islog: print(l[:100]); first=False; last=None; continue
    m=re.match(r'^(MemTotal|MemAvailable): ',l)
    if m and m[1] not in mem: mem.add(m[1]); print(l); continue
    if keep.match(l) or ev.match(l): print(l[:300])
