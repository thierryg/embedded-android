#!/bin/bash
# try.sh - try each shared library flavor (jar, aar, static, service, dynamic) and print the results
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $REPO/examples/04b-shared-library
export AA_WORK=$LAB/w
. ../lib.sh; cd $REPO/examples/04b-shared-library
rep() { sh_user "content call --uri content://org.example.greeting.app.$1 --method $2 ${3:+--arg $3}"; }
inst() { push bin/$1; sh_user "pm install -r -t $T/$1"; }
for w in jar aar uses optional fallback static service dynamic; do echo "--- $w: $(inst app-$w.apk)"; done
for w in jar aar optional fallback service dynamic; do echo "### $w"; rep $w direct; done
rep aar ui; rep dynamic dynamic; rep dynamic dynamic writable; rep service remote; rep jar loaders; rep jar native
echo "### static lib"
inst greeting-library-1.apk; inst greeting-library-2.apk; inst app-static.apk
sh_user "pm list packages | grep greeting; pm list libraries -v | grep greeting; pm list libraries"  | grep greeting
rep static direct; rep static ui; rep static loaders
echo "### service"; inst greeting-service-1.apk
rep service remote; inst greeting-service-2.apk; rep service remote; sleep 2; rep service remote
