#!/bin/bash
# names of the files only: a clone without the contents
cd "$(dirname "$0")"
for p in frameworks/base packages/apps/Settings packages/apps/Launcher3 packages/modules/Connectivity packages/modules/Permission packages/modules/Wifi packages/modules/Bluetooth packages/services/Telephony packages/modules/HealthFitness frameworks/libs/systemui packages/providers/MediaProvider libcore; do
  n=${p//\//_}; [ -d $n ] || git clone -q --filter=blob:none --no-checkout --depth 1 -b android17-qpr2-release https://android.googlesource.com/platform/$p $n
  echo "$p java $(git -C $n ls-tree -r --name-only HEAD | grep -v -i test | grep -c '\.java$') kt $(git -C $n ls-tree -r --name-only HEAD | grep -v -i test | grep -c '\.kt$')"
done
