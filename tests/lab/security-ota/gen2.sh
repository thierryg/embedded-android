#!/bin/bash
# gen2.sh - how the difference is computed
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp/system/update_engine/payload_generator
grep -nE '^(bool|void|size_t|InstallOperation|std::|static|class|[A-Za-z:<>]+) .*\(' delta_diff_utils.cc | cut -c1-140
sed -n '/^bool DeltaReadPartition/,/^}/p' delta_diff_utils.cc
sed -n '/^bool DeltaMovedAndZeroBlocks/,/^}/p' delta_diff_utils.cc
sed -n '/^bool ReadExtentsToDiff/,/^}/p' delta_diff_utils.cc | head -190
