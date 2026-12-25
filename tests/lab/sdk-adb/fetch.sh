#!/bin/bash
# fetch.sh - check which Google URLs give AOSP sources, build numbers, Maven metadata and documentation without account
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
set -o pipefail; cd $LAB/tmpI; mkdir -p fetch; cd fetch
G=https://android.googlesource.com
echo "1"; curl -fsS "$G/platform/frameworks/base/+/refs/tags/android-17.0.0_r1/core/api/current.txt?format=TEXT" | base64 -d | head -3
echo "2"; curl -fsS "$G/platform/frameworks/base/+archive/refs/tags/android-17.0.0_r1/core/api.tar.gz" | tar -tz | head -5
echo "3"; git ls-remote --tags --refs $G/platform/manifest 'android-17*' 'android-security-17*' | awk '{print $2}'
echo "4"; curl -fsS https://ci.android.com/builds/branches/aosp-android-latest-release/status.json | tr '{' '\n' | sed -n 's/.*"last_known_good_build":"\([0-9]*\)".*"name":"\(aosp_cf_x86_64[^"]*\)".*/\1 \2/p'
echo "5"; curl -fsSL -r 0-200 https://ci.android.com/builds/submitted/17174557/aosp_cf_x86_64_only_phone-userdebug/latest/raw/manifest_17174557.xml | head -3
echo; echo "6"; curl -fsS https://dl.google.com/dl/android/maven2/androidx/core/core/maven-metadata.xml | grep -E "latest|release"
curl -fsS https://dl.google.com/dl/android/maven2/androidx/core/core/1.18.0/core-1.18.0.pom | grep -A6 "<license>" | head -8
echo "8"; curl -fsS https://source.android.com/static/docs/core/architecture/kernel/gki-android17-6_18-release-builds.json -o gki.json; python3 -I -c "
import json; d=json.load(open('gki.json')); print(type(d), list(d)[:5] if isinstance(d,dict) else d[0])
print(json.dumps(d)[:900])"
echo "9"; for u in https://developer.android.com/tools/adb.md https://source.android.com/docs/core/architecture.md https://source.android.com/docs/core/architecture.md.txt; do curl -s -o /dev/null -w "%{http_code} %{content_type} %{url}\n" $u; done
curl -s -o /dev/null -w "%{http_code} %{content_type}\n" -H 'Accept: text/markdown' https://source.android.com/docs/core/architecture
echo "10"; curl -fsSL https://get.perfetto.dev/trace_processor | head -c 60
echo "11"; curl -fsS "https://android.googlesource.com/?format=JSON" | tail -n +2 | python3 -I -c "import json,sys; d=json.load(sys.stdin); print(len(d), len([k for k in d if k.startswith('platform/')]), len([k for k in d if k.startswith('kernel/')]), len([k for k in d if k.startswith('device/')]))"
curl -fsS "https://android.googlesource.com/platform/prebuilts/module_sdk/?format=JSON" | tail -n +2 | head -3
