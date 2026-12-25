#!/bin/bash
# cli.sh - run the help of sdkmanager, avdmanager, apkanalyzer, lint and retrace in a container
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; export AA_WORK=$S/w; P=$REPO; R=$P/examples/container.sh
T=$S/w/aosp/prebuilts/cmdline-tools/tools; cat $T/source.properties; 
cp -rn $T $S/w/tools/cmdline-tools-I 2>/dev/null; T=$S/w/tools/cmdline-tools-I; ls $T/bin; chmod +x $T/bin/* 
cd $S/w/build
for t in "sdkmanager --help" "sdkmanager --version" "avdmanager list target" "avdmanager" "avdmanager create avd" "apkanalyzer" "lint --version" "retrace --help" "screenshot2 --help"; do echo "=== $t"; timeout 60 $R env ANDROID_HOME=/tmp/sdk JAVA_OPTS=-XX:-UsePerfData $T/bin/$t 2>&1 </dev/null | head -150; done
