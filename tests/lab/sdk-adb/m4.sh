#!/bin/bash
# m4.sh - compare metalava stubs with annotations or documentation excluded, or without nullness annotations
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; export AA_WORK=$S/w; P=$REPO
R=$P/examples/container.sh
W=$S/w/build/I-meta; cd $W
CP=$(ls $S/w/tools/metalava/*.jar | tr '\n' ':')$S/w/tools/kotlinc/lib/kotlin-stdlib.jar
for o in "--exclude-annotations" "--exclude-documentation-from-stubs" ""; do echo "== $o"
$R java -cp "$CP" com.android.tools.metalava.Driver main --source-files opal.txt --stubs s1 $o 2>&1 | grep -v '^	at' | head -5; cat s1/android/os/SystemProperties.java; done
sed 's/@NonNull //g; s/@Nullable //g' opal.txt > o2.txt
$R java -cp "$CP" com.android.tools.metalava.Driver --source-files o2.txt --stubs s2 2>&1 | grep -v '^	at' | head; cat s2/android/os/SystemProperties.java
