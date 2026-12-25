#!/bin/bash
# glog.sh REPO REV PATH N: print the last commits of a path
for i in 1 2 3 4 5 6; do j=$(curl -sSfL "https://android.googlesource.com/$1/+log/$2/$3?format=JSON&n=$4" 2>/dev/null); [ -n "$j" ] && break; sleep $((i*10)); done
tail -n +2 <<<"$j" | python3 -I -c "
import json,sys
for c in json.load(sys.stdin)['log']: print(c['commit'][:12],c['committer']['time'],'|',c['message'][:900].replace('\n','\n    '))"
