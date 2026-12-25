#!/bin/bash
# more.sh - run the Docker check-config script on a kernel config, and read LSM references
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/N; mkdir -p moby sea
curl -sSfL -m 30 -o moby/check-config.sh https://raw.githubusercontent.com/moby/moby/master/contrib/check-config.sh
docker run --rm --network none --read-only --memory 256m -v $PWD/moby:/m:ro -v $PWD/config.txt:/config.txt:ro android-lab bash /m/check-config.sh /config.txt 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep -iE "missing|Necessary|Optional|cgroup hier" 
curl -sSfL -m 60 -o sea/p.pdf https://www.ndss-symposium.org/wp-content/uploads/2017/09/02_4.pdf; pdftotext sea/p.pdf sea/p.txt; grep -niE "tomoyo|smack|apparmor|path-?based" -B2 -A3 sea/p.txt | head -60
grep -n "struct lsm_prop" -A8 k/include/linux/security.h | head -40
python3 -I - <<'P'
import json,glob
for f in glob.glob('gki*.json'):
    for c in json.load(open(f)):
        if c['sha'][:12] in('1a5787e547f7','cb1b61b212c6','1cc8a421fc98','a6080762a681'): print(c['sha'][:12], c['commit']['message'][:900]); print('----')
P
