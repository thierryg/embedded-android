#!/bin/bash
# test.sh - check the index reader, the interface of the library, and the program on the device.
cd "$(dirname "$0")" && . ../lib.sh
out=$AA_WORK/build/10c-sdk

# 1. The index of a repository: Python and bash give the same lines.
same=0
for options in "" "--channel 3" "--channel 3 --urls tools" "--os windows opal" "nothing"; do
    a=$(python3 sdkindex.py --file test/index.xml $options)
    b=$(./sdkindex.sh --file test/index.xml $options)
    [ "$a" = "$b" ] && same=$((same + 1))
done
expect "sdkindex.py and sdkindex.sh agree (5 cases)" '^5$' "$same"
expect "the channel hides the previews" '^2 packages$' "$(python3 sdkindex.py --file test/index.xml)"

# 2. What the stubs contain, and what they hide.
stubs=$(cat "$out/stubs-opal/org/example/opal/OpalInfo.java")
expect "the stubs have a body that throws" 'getSdkVersion\(\) \{ throw new RuntimeException\("Stub!"\)' "$stubs"
expect "the @hide method is not in the stubs" '^0$' "$(grep -c getHardware <<<"$stubs")"
# try JAR: compile the client against this jar and print the messages of the compiler
try() {
    (cd "$out/client" && "$HERE/container.sh" sh -c 'mkdir /tmp/try; javac -source 17 -target 17 \
        -Xlint:-options -cp "$0" -d /tmp/try $(find org -name "*.java")' "$1" 2>&1)
}
err=$(try "$AA_WORK/tools/sdk/public/android.jar")
expect "the public SDK does not know our library" 'package org.example.opal does not exist' "$err"
expect "nor the hidden class of the platform" 'cannot find symbol' "$err"
expect "the extended SDK knows both" '^$' "$(try "$out/android-opal.jar")"

# 3. Changes of the interface.
mkdir -p "$out/changed"
cp -r src/lib/. "$out/changed/"
sed -i 's/getProduct(String prefix)/getProduct(String prefix, int max)/' "$out/changed/org/example/opal/OpalInfo.java"
change=$(OPAL_SRC=$out/changed ./mksdk.sh build 2>&1)
expect "a change that api/current.txt does not record stops the build" 'run mksdk.sh update-api' "$change"
change=$(OPAL_SRC=$out/changed ./mksdk.sh compat api/released-2.txt 2>&1)
expect "a method that disappears breaks compatibility" 'error: .*Removed method org.example.opal.OpalInfo.getProduct' "$change"
expect "the present interface is compatible" '^compatible$' "$(./mksdk.sh compat api/released-2.txt 2>&1)"

# 4. An add-on in a repository of our own.
index=$(./mkaddon.sh bin/opal-stubs.jar "$out/www")
line=$(python3 sdkindex.py --file "$index" --urls)
expect "the index of our add-on is readable" '^add-ons;addon-opal-example-37 +1 +stable .* none$' "$line"
expect "in bash too" '^same$' "$([ "$line" = "$(./sdkindex.sh --file "$index" --urls)" ] && echo same)"
if [ -x "$AA_WORK/tools/cmdline-tools/bin/sdkmanager" ]; then
    cp test/sdkmanager.sh "$out/"
    (cd "$out" && "$HERE/container.sh" bash ./sdkmanager.sh "$out/www" "$AA_WORK/tools/cmdline-tools") > "$out/manager.txt"
    expect "sdkmanager installs the add-on" '/tmp/sdk/add-ons/addon-opal-example-37/libs/opal-stubs.jar' "$(cat "$out/manager.txt")"
else
    echo "skip the installation by sdkmanager: it is not in $AA_WORK/tools/cmdline-tools"
fi

# 5. The public servers, if there is a network.
if [ "$(TIMEOUT=8 ./public.sh tags platform/manifest 'android-17.0.0_r1' 2>/dev/null)" = android-17.0.0_r1 ]; then
    expect "one file without a clone" 'Signature format' \
        "$(./public.sh file platform/frameworks/base refs/tags/android-17.0.0_r1 core/api/module-lib-current.txt | sed -n 1,3p)"
    expect "the last good build of a branch" '^[0-9]+ aosp_cf_x86_64' "$(./public.sh build)"
    expect "an artifact of Maven and its license" 'license: .*Apache' "$(./public.sh maven androidx.core:core)"
else
    echo "skip public.sh: no network"
fi

# 6. On the device, the program meets the real library.
need_device
push bin/client.jar && push bin/opal.jar
run() { sh_user "CLASSPATH=$1 app_process /system/bin org.example.client.Main 2>&1"; }
client=$(run $T/client.jar:$T/opal.jar)
echo "$client"
expect "the library answers" 'SDK: 37\.[0-9]+, library level 2' "$client"
expect "the hidden class of the platform answers" 'services: [0-9]{3}' "$client"
run $T/client.jar >/dev/null
expect "without the library, the class is missing" 'NoClassDefFoundError.*Lorg/example/opal/OpalInfo' \
    "$(sh_user "logcat -d -t 500 -s AndroidRuntime")"
sh_user "rm -f /data/local/tmp/client.jar /data/local/tmp/opal.jar"
finish
