#!/bin/bash
# t36c.sh - run the lan subcommand of the netmaps BPF map reader
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/36-bpf-maps; . ../lib.sh
push bin/netmaps; sh_root "$T/netmaps lan"; sh_root "rm $T/netmaps"
