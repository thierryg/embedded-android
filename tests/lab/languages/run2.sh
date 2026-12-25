#!/bin/bash
# measurement on the second device, under the lock
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
E=$REPO/examples
C=$E/cuttlefish/cvd.sh
free -g | head -2; uptime
$C start; sleep 45
cd $E/04d-flutter
bash -c '. ../lib.sh; install_apk bin/baseline.apk; install_apk bin/cross.apk'
./measure.sh 7; uptime
bash -c '. ../lib.sh; sh_user "logcat -d | grep -a cross:"; sh_user "pm uninstall org.example.baseline; pm uninstall org.example.cross"'
cd $E/04c-languages; for i in 1 2 3; do ./test.sh; done
$C stop
uptime
