#!/bin/bash
# look.sh - start the vault on the shared device for 25 seconds, and search its code in the memory of crosvm
# Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
: "${REPO:?}" "${AA_WORK:?}"
. $REPO/examples/lib.sh
app=org.example.opal.vault
install_apk $REPO/examples/43-vm/bin/opalvault.apk
sh_user "pm grant $app android.permission.MANAGE_VIRTUAL_MACHINE"
sh_user "am instrument -w -e hold 25 -e commands \"put CODE-7391\" $app/.Main" > /dev/null &
sleep 6
time $REPO/examples/43-vm/guest-memory.sh vault CODE-7391
wait
sh_user "pm uninstall $app"
