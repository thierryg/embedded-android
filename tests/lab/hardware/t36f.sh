#!/bin/bash
# t36f.sh - plug a simulated ethernet cable and test nc inside its network namespace
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/36-ethernet; . ../lib.sh
push cable.sh
sh_root "$T/cable.sh plug eth9 10.9.0.1/24; cat $T/cable.pid; ps -A -o PID,ARGS | grep -E 'nc|sleep'"
sh_root 'read p < /data/local/tmp/cable.pid; timeout 2 nsenter -t $p -n sh -c "nc -L -p 7777 echo hello; echo status \$?"; nsenter -t $p -n sh -c "nc --help" | head -30; nsenter -t $p -n netstat -ltn'
sh_root "$T/cable.sh unplug eth9; rm $T/cable.sh"
