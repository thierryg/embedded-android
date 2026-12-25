#!/bin/bash
# test.sh - the files of the product, without a device: well-formed XML, known elements, and
# resources that exist in the framework.
cd "$(dirname "$0")" && . ../lib.sh

for file in product/etc/*/*.xml; do
    # Root element and children that SystemConfig and DefaultPermissionGrantPolicy accept there.
    case $file in
        */permissions/*) root=permissions known='feature|unavailable-feature' ;;
        */sysconfig/*) root=config known='allow-in-power-save' ;;
        */default-permissions/*) root=exceptions known='exception|permission' ;;
    esac
    out=$(python3 - "$file" <<'PY'
import sys
import xml.etree.ElementTree as tree
top = tree.parse(sys.argv[1]).getroot()
print(top.tag, *sorted({e.tag for e in top.iter() if e is not top}))
PY
    )
    expect "$file" "^$root( ($known))+$" "$out"
done
for overlay in Framework Settings; do
    out=$("$AA_WORK/tools/bin/aapt2" dump resources "bin/Opal${overlay}Overlay.apk")
    expect "the $overlay overlay has its values" "(config_enableAutoPowerModes|def_screen_off_timeout)" "$out"
done
finish
