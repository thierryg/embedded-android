#!/bin/bash
# ackdiff.sh - download the kernel of the device and Linux 6.18.32, and compare them.
# Used by: ch. 45b, the difference measured.
# compare the ACK of the device with Linux 6.18.32
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
set -euo pipefail
H=$LAB/w/h; mkdir -p $H/dl $H/up618 $H/ackdiff
C=7db742ad9d16a7d148b90d8d776f0dcf046bd2c0
[ -f $H/up618/linux-6.18.32/Makefile ] || curl -fsSL https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.18.32.tar.xz | tar -xJ -C $H/up618
[ -s $H/dl/ack.tar.gz ] || curl -fsSL --retry 3 --retry-delay 30 -o $H/dl/ack.tar.gz https://android.googlesource.com/kernel/common/+archive/$C.tar.gz
ls -la $H/dl
nice python3 -I $H/ackdiff.py $H/dl/ack.tar.gz $H/up618/linux-6.18.32 $H/ackdiff
