#!/bin/bash
# exp4-sepolicy.sh - launch the live SELinux policy example of the repository
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w; bash $REPO/examples/41-sepolicy/live.sh
