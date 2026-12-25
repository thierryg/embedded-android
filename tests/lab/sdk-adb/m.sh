#!/bin/bash
# m.sh - download metalava from Google Maven and copy its libraries from the AOSP prebuilts
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB
M=$S/w/tools/metalava; mkdir -p $M; cd $M
B=https://dl.google.com/dl/android/maven2/com/android/tools/metalava
for a in metalava metalava-model metalava-model-psi metalava-model-source metalava-model-text metalava-model-turbine metalava-reporter; do
  curl -fsSL -o $a.jar $B/$a/1.0.0-alpha16/$a-1.0.0-alpha16.jar || echo fail $a; done
cd $S/w/aosp/prebuilts/metalava; ls com/android/tools | head -30; ls com/android/tools/metalava 2>/dev/null
grep -oE '"[a-z][^"]*\.jar"' Android.bp | tr -d '"' | grep -v antlr | while read j; do cp $j $M/; done
ls org/jetbrains/kotlin/kotlin-stdlib org/jetbrains/kotlinx 2>/dev/null
sed -n 150,330p Android.bp
ls -la $M | awk '{s+=$5; print $5,$9} END{print s}'
