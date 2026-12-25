#!/bin/bash
# clean39b.sh - remove the leftover vold volume key files of a test adopted volume
for d in /data/misc_de/0/vold/volume_keys /data/misc_ce/0/vold/volume_keys; do
  V=$d/d38f39d6-aff9-4718-a6a9-33ffd79aa600
  ls -l $V/default
  rm $V/default/encrypted_key $V/default/version
  rmdir $V/default $V $d && rmdir ${d%/volume_keys}
done
ls -ld /data/misc_de/0/vold /data/misc_ce/0/vold
