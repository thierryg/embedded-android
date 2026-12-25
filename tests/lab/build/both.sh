#!/bin/bash
# both.sh - run my tests of the second device, inside one turn of the lock
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; P=$REPO
export AA_WORK=$S/w OPAL_LOCKED=1
timeout 300 bash $S/b/sh/diag.sh > $S/b/diag.log 2>&1
timeout 900 $P/examples/10-adb-protocol/test-modes.sh > $S/b/modes3.log 2>&1
timeout 400 $P/examples/09-images/test-boot.sh > $S/b/boot-test3.log 2>&1
true
timeout 400 $P/examples/09-images/test-boot.sh > $S/b/boot-test4.log 2>&1
