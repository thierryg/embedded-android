#!/bin/bash
# wait until the 7th HAL (boot) is measured and restored, stop my first script, then queue the second run
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
H=$LAB/w/h
until [ "$(awk '/^== /{n++} n>=7 && /^0$/{print 1; exit}' $H/nohal.log)" = 1 ]; do
    kill -0 1129772 2>/dev/null || break; sleep 0.3
done
kill -TERM 1129772 2>/dev/null; date; echo "TERM sent"
while kill -0 655828 2>/dev/null; do sleep 2; done
date; echo "first script finished, lock released"
flock $LAB/w/cvd2.lock bash $H/nohal2.sh > $H/nohal2.log 2>&1
date; echo "second run finished"; grep "^==" $H/nohal2.log
