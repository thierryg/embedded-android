#!/bin/bash
# exp4-locked.sh - launch the locked device example of the repository
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w; bash $REPO/examples/42-locked/locked.sh
