#!/bin/bash
# ue2.sh - ApplyPayload, timestamp checks, source hash, minor versions
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp/system/update_engine
echo "== ApplyPayload"; sed -n '/^bool UpdateAttempterAndroid::ApplyPayload(/,/^}/p' aosp/update_attempter_android.cc | head -210
echo "== ValidateManifest"; sed -n '/^ErrorCode DeltaPerformer::ValidateManifest/,/^}/p' payload_consumer/delta_performer.cc
echo "== versions"; grep -nE 'const (uint64|uint32|int)' payload_consumer/payload_constants.{h,cc}; sed -n '/^kPartitionNameKernel/,$p' payload_consumer/payload_constants.cc | grep -n 'case' 
