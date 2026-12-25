#!/bin/bash
# ex.sh - check what happens when the order of the confinement steps changes, with two variants
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
N=$LAB/N; E=$REPO/examples/41b-confine
cd $E; . ../lib.sh
CC="$AA_WORK/tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/clang --target=x86_64-linux-android35 -O2 -w"
python3 - <<'P'
import re
s=open('confine.c').read()
ns='    {"namespaces", step_namespaces, 1},\n'; pr='    {"privileges", step_privileges, 0},\n'; ll='    {"landlock", step_landlock, 0},\n'; sc='    {"seccomp", step_seccomp, 0},\n'
assert ns+pr+ll+sc in s
N='$LAB/N/'
open(N+'exa.c','w').write(s.replace(ns+pr,pr+ns)); open(N+'exb.c','w').write(s.replace(ll+sc,sc+ll))
P
for v in a b; do $CC -o $N/ex$v $N/ex$v.c; push $N/ex$v opal_ex$v; echo "== $v"; sh_root "timeout 60 $T/opal_ex$v $T/opal.e; rm -f $T/opal_ex$v" 2>&1 | head -24; done
