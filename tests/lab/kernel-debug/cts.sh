#!/bin/bash
# cts.sh - run one command of cts-tradefed in the container of the shared device, offline.
# Used by: ch. 52, first results; became 52-cts/cts.sh.
# cts.sh ARGUMENT... - run one command of cts-tradefed in the container of the shared device, offline.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
D=$LAB/w/cvd; H=$D/cts/android-cts
exec docker exec -u "$(id -u)" -e HOME=$D/cts/home -e DISABLE_CLEARCUT=1 -e USE_ATS=false -e ENABLE_XTS_DYNAMIC_DOWNLOADER=false \
  -e PATH=$D/bin:/usr/bin:/bin -e TRADEFED_OPTS="-Dhttps.proxyHost=127.0.0.1 -Dhttps.proxyPort=9 -Dhttp.proxyHost=127.0.0.1 -Dhttp.proxyPort=9 -Dhttp.nonProxyHosts=androidpartner.googleapis.com" \
  -w $D/cts android-cvd timeout 900 $H/tools/cts-tradefed "$@"
