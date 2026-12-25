#!/bin/bash
# mkaddon.sh - pack a library as an add-on of the SDK, and write the index of its repository.
#
# Usage: mkaddon.sh STUBS.jar DIRECTORY
#
# DIRECTORY receives addon-opal-r01.zip and addon.xml. Put both on a web server, and name
# addon.xml in ~/.android/repositories.cfg of the workstations: sdkmanager lists the add-on.
set -euo pipefail
[ $# = 2 ] || { sed -n '4s/^# //p' "$0" >&2; exit 2; }
stubs=$(realpath "$1")
mkdir -p "$2"
www=$(realpath "$2")
name=addon-opal-example-37
work=$(mktemp -d)
trap 'rm -r "${work:?}"' EXIT
mkdir -p "$work/$name/libs"
cp "$stubs" "$work/$name/libs/opal-stubs.jar"
touch -d 2026-12-01T00:00:00Z "$work/$name/libs/opal-stubs.jar"
(cd "$work" && TZ=UTC zip -q -X -D -FS "$www/addon-opal-r01.zip" "$name/libs/opal-stubs.jar")

# [snippet:index]
cat > "$www/addon.xml" <<X
<?xml version="1.0" encoding="utf-8"?>
<addon:sdk-addon xmlns:addon="http://schemas.android.com/sdk/android/repo/addon2/03"
    xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <channel id="channel-0">stable</channel>
  <remotePackage path="add-ons;$name">
    <type-details xsi:type="addon:addonDetailsType">
      <api-level>37</api-level>
      <codename></codename>
      <base-extension>true</base-extension>
      <vendor><id>example</id><display>Example</display></vendor>
      <tag><id>opal</id><display>Opal</display></tag>
      <libraries>
        <library name="org.example.opal" localJarPath="opal-stubs.jar">
          <description>Library of the product opal</description>
        </library>
      </libraries>
    </type-details>
    <revision><major>1</major></revision>
    <display-name>Opal add-on for Android 37</display-name>
    <channelRef ref="channel-0"/>
    <archives><archive><complete>
      <size>$(stat -c %s "$www/addon-opal-r01.zip")</size>
      <checksum type="sha1">$(sha1sum "$www/addon-opal-r01.zip" | cut -d' ' -f1)</checksum>
      <url>addon-opal-r01.zip</url>
    </complete></archive></archives>
  </remotePackage>
</addon:sdk-addon>
X
# [/snippet]
echo "$www/addon.xml"
