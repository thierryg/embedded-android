#!/bin/bash
# exp4-verity.sh - launch the dm-verity example of the repository
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w; bash $REPO/examples/42-avb/verity.sh
