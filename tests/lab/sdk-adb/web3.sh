#!/bin/bash
# web3.sh - fetch package and documentation pages, and query Fedora for the android-tools version
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB
python3 bin/page.py https://packages.debian.org/trixie/adb https://packages.debian.org/trixie/android-sdk-platform-tools-common https://packages.debian.org/trixie/heimdall-flash https://packages.ubuntu.com/noble/adb https://packages.ubuntu.com/resolute/adb https://packages.gentoo.org/packages/dev-util/android-tools https://packages.gentoo.org/packages/app-mobilephone/scrcpy https://developers.google.com/android/images https://developers.google.com/android/ota https://developers.google.com/android/drivers https://source.android.com/docs/compatibility/cts/downloads https://source.android.com/docs/core/ota/modular-system https://source.android.com/docs/setup/test/flash https://source.android.com/docs/core/architecture/bootloader/fastbootd https://source.android.com/docs/core/architecture/bootloader/locking_unlocking https://source.android.com/docs/core/tests/vts https://developer.android.com/studio/terms https://developers.google.com/android/guides/setup
for r in f43 f44 epel9 epel10; do printf "$r: "; curl -s -m 20 "https://mdapi.fedoraproject.org/$r/pkg/android-tools" | python3 -I -c 'import json,sys
try:
  d=json.load(sys.stdin); print(d.get("basename"),d.get("version"),d.get("release"), d.get("summary"))
except Exception as e: print("none")'; done
curl -s -m 20 "https://bodhi.fedoraproject.org/updates/?packages=android-tools&rows_per_page=5" -H 'Accept: application/json' | python3 -I -c 'import json,sys
for u in json.load(sys.stdin)["updates"]: print(u["title"],u["status"],u["release"]["name"])'
curl -sI -m 20 https://dl.google.com/android/repository/platform-tools-latest-linux.zip | grep -iE 'HTTP|length|modified'
