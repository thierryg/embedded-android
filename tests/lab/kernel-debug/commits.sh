#!/bin/bash
# commits.sh - fetch the commits only of android17-6.18, and count the prefixes of the subjects.
# Used by: ch. 45b, table of the prefixes.
# commits only (no trees, no files) of the ACK branch: enough to count the prefixes of the subjects
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
set -euo pipefail
H=$LAB/w/h
[ -d $H/ackgit ] || git init -q --bare $H/ackgit
cd $H/ackgit
git -c protocol.version=2 fetch -q --filter=tree:0 --shallow-since=2025-11-30 https://android.googlesource.com/kernel/common refs/heads/android17-6.18:refs/heads/ack
git log --format=%s ack | wc -l; du -sh .
