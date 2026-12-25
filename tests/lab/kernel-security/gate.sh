#!/bin/bash
# gate.sh - run the BPF gate example attached to a cgroup on the device
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $REPO/examples/41b-confine; . ../lib.sh
push bin/gate; push bin/gate.bpf.o
sh_root "timeout 20 $T/gate $T/gate.bpf.o; rm -f $T/gate $T/gate.bpf.o; ls /sys/fs/cgroup | grep opal" 2>&1 | tail -30
