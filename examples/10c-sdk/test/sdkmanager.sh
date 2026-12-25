#!/bin/bash
# sdkmanager.sh - in the container: serve a repository on localhost and install its add-on.
#
# Usage: sdkmanager.sh DIRECTORY CMDLINE_TOOLS      (DIRECTORY holds addon.xml)
# Nothing comes from outside: the container has no network, and our package has no license to accept.
mkdir -p /tmp/.android /tmp/sdk
cd "$1" || exit 1
python3 -m http.server 8099 --bind 127.0.0.1 >/dev/null 2>&1 &
sleep 1
# [snippet:cfg]
cat > ~/.android/repositories.cfg <<X
count=1
enabled00=true
disp00=Opal
src00=http://127.0.0.1:8099/addon.xml
X
# [/snippet]
manager() { sh "$2/bin/sdkmanager" --sdk_root=/tmp/sdk --no_https "$1" </dev/null 2>/dev/null | tr '\r' '\n' | grep '^ *add-ons'; }
manager --list "$2"
manager 'add-ons;addon-opal-example-37' "$2"
echo "installed:"
manager --list_installed "$2"
find /tmp/sdk -name '*.jar'
