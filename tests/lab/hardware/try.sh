#!/bin/bash
# try.sh FILE: push a script, run it as root, remove it
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/37-modem-at || exit 1
. ../lib.sh
push "$1" tryF.sh
sh_root "sh /data/local/tmp/tryF.sh; rm -f /data/local/tmp/tryF.sh"
