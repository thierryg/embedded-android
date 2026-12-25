#!/bin/bash
# night2.sh - second device: the complete nightly job, with its boot and its end.
# Used by: ch. 52, output of night.sh; 52-product-test.
# night2.sh - second device: the nightly job of examples/52-product-test, complete, with its boot
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w CVD_MEM=3072 CVD_CPUS=3
cd $REPO/examples/52-product-test
date; time ./night.sh CtsGestureTestCases; echo "status $?"; date; docker ps --format '{{.Names}}'
