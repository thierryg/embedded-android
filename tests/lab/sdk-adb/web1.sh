#!/bin/bash
# web1.sh - query GitHub for license, activity and latest release of third-party Android tools
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/tmpI
gh() { curl -s -m 20 -H 'Accept: application/vnd.github+json' "https://api.github.com/repos/$1" | python3 -I -c '
import json,sys
d=json.load(sys.stdin); print(d.get("full_name"), "|", (d.get("license") or {}).get("spdx_id"), "| pushed", (d.get("pushed_at") or "")[:10], "| archived", d.get("archived"), "|", (d.get("description") or "")[:110])'
curl -s -m 20 "https://api.github.com/repos/$1/releases/latest" | python3 -I -c '
import json,sys
d=json.load(sys.stdin); print("    latest:", d.get("tag_name"), (d.get("published_at") or "")[:10])'; }
for r in Genymobile/scrcpy skylot/jadx baksmali/smali google/smali google/bundletool iBotPeaches/Apktool google/perfetto Benjamin-Dobell/Heimdall ~grimler/Heimdall bkerler/edl bkerler/mtkclient linux-msm/qdl topjohnwu/Magisk ClementTsang/bottom robolectric/robolectric google/android-cuttlefish pxb1988/dex2jar JakeWharton/pidcat google/aosp-android-latest M0Rf30/android-udev-rules nmeum/android-tools ssut/payload-dumper-go vm03/payload_dumper unix3dgforce/lpunpack google/sanitizers rockchip-linux/rkdeveloptool nxp-imx/mfgtools google/ksp androidx/androidx android/skills Genymobile/gnirehtet; do gh $r; sleep 1; done 2>&1
