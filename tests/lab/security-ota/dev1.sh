#!/bin/bash
# dev1.sh - read-only questions about updates to the shared device
# Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
: "${REPO:?}" "${AA_WORK:?}"

C=$REPO/examples/cuttlefish/cvd.sh
$C sh 'update_engine_client --help 2>&1 | head -60; echo; bootctl 2>&1 | head -30; for c in hal-info get-number-slots get-current-slot get-active-boot-slot; do echo "$c: $(bootctl $c)"; done; for s in 0 1; do echo "slot $s: suffix $(bootctl get-suffix $s) bootable $(bootctl is-slot-bootable $s; echo $?) successful $(bootctl is-slot-marked-successful $s; echo $?)"; done; bootctl get-snapshot-merge-status; snapshotctl 2>&1 | head -40; snapshotctl dump; ls -laR /metadata/ota /data/ota /data/ota_package /data/misc/update_engine 2>/dev/null | head -40; cat /system/etc/init/update_engine.rc /system/etc/init/update_verifier.rc; ls -l /system/etc/update_engine /system/etc/security/otacerts.zip; cat /system/etc/update_engine.conf; df -h /data /metadata | cat; lpdump --slot 0 | head -40'
