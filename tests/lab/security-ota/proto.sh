#!/bin/bash
# proto.sh - field numbers of the manifest
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
F=$LAB/w/aosp/system/update_engine/update_metadata.proto
sed -n 17,130p $F
grep -vE '^ *//|^$' $F | sed -n '/^message Extent/,/^message PartitionUpdate/p;/^message DynamicPartitionGroup/,/^message DeltaArchive/p;/^message ApexInfo/,/^}/p'
