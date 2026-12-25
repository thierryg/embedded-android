#!/bin/bash
# getk.sh - fetch the parts of kernel/common used in the text, at the commit of the device.
# Used by: ch. 45 and 45b, source of the listings and numbers.
# fetch parts of kernel/common at the commit of the device
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
R=7db742ad9d16a7d148b90d8d776f0dcf046bd2c0
D=$LAB/w/h/common; mkdir -p "$D"; cd "$D" || exit 1
one() { p=$1; [ -d "$p" ] && [ -n "$(ls -A "$p")" ] && return; mkdir -p "$p"
  for i in 1 2 3 4; do curl -sSfL --retry 2 -m 900 "https://android.googlesource.com/kernel/common/+archive/$R/$p.tar.gz" | tar -xz -C "$p" --no-same-owner && return; sleep $((i*5)); done; echo "FAILED $p"; }
export -f one; export R
printf '%s\n' arch/x86 arch/arm64 drivers/android drivers/dma-buf drivers/staging drivers/leds drivers/base drivers/char fs gki include init kernel lib mm rust scripts security bazel block tools/include tools/objtool tools/build tools/lib tools/arch tools/scripts samples ipc usr certs drivers/block drivers/power | xargs -P4 -I{} bash -c 'one {}'
for f in Makefile Kbuild Kconfig Kconfig.ext BUILD.bazel modules.bzl README.md build.config.common build.config.gki build.config.x86_64 build.config.gki.x86_64 build.config.gki.aarch64 .clang-format; do
 curl -sSfL "https://android.googlesource.com/kernel/common/+/$R/$f?format=TEXT" | base64 -d > "$f" || echo "FAILED $f"; done
cd ..; for x in "kernel/build e87de61feda6df60866f0921fc19917c6ae3a498 kbuild" "kernel/common-modules/virtual-device 138b39b97781f34fe3cbfccad59e32a7dd0d3a5f vd"; do set -- $x; mkdir -p $3; curl -sSfL "https://android.googlesource.com/$1/+archive/$2.tar.gz" | tar -xz -C $3 --no-same-owner || echo "FAILED $1"; done
du -sh common kbuild vd; echo finished
