#!/bin/bash
# localrepo.sh - publish an SDK add-on in a local HTTP repository and install it with sdkmanager
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
. $LAB/tmpI/env
B=$S/w/build/I-repo; N=addon-opal-example-37; mkdir -p $B/www $B/pkg/$N/libs
cd $B
cp $S/w/build/10c-sdk/opal-stubs.jar pkg/$N/libs/
(cd pkg && python3 -c "
import zipfile,os,sys
z=zipfile.ZipFile('../www/addon-opal-r01.zip','w',zipfile.ZIP_DEFLATED)
for d,_,fs in os.walk('$N'):
    for f in fs: z.write(os.path.join(d,f))
z.close()")
size=$(stat -c %s www/addon-opal-r01.zip); sum=$(sha1sum www/addon-opal-r01.zip | cut -d' ' -f1)
cat > www/addon.xml <<X
<?xml version="1.0" encoding="utf-8"?>
<addon:sdk-addon xmlns:addon="http://schemas.android.com/sdk/android/repo/addon2/03"
    xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <channel id="channel-0">stable</channel>
  <remotePackage path="add-ons;$N">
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
      <size>$size</size>
      <checksum type="sha1">$sum</checksum>
      <url>addon-opal-r01.zip</url>
    </complete></archive></archives>
  </remotePackage>
</addon:sdk-addon>
X
cat > run.sh <<'X'
B=$1; CT=$2; mkdir -p /tmp/.android /tmp/sdk; cd $B/www; python3 -m http.server 8099 --bind 127.0.0.1 >/tmp/http.log 2>&1 &
sleep 1
printf 'count=1\nenabled00=true\ndisp00=Opal\nsrc00=http://127.0.0.1:8099/addon.xml\n' > /tmp/.android/repositories.cfg
export ANDROID_HOME=/tmp/sdk
c() { sh $CT/bin/sdkmanager --sdk_root=/tmp/sdk --no_https "$@" </dev/null 2>&1 | tr '\r' '\n' | grep -vE '^\[|^ *$|Failed to|IO exc' ; }
c --list | tail -12
echo ===; c 'add-ons;addon-opal-example-37' | tail -5; echo; find /tmp/sdk -type f; echo; c --list_installed | tail -4;  grep -o '<localPackage.*' /tmp/sdk/add-ons/*/package.xml | head -c 900
X
timeout 200 $R bash $B/run.sh $B $S/w/tools/cmdline-tools-I
