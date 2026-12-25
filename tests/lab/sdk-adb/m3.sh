#!/bin/bash
# m3.sh - add kotlin-reflect for metalava, save its help, and list the jar files that it loads
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; export AA_WORK=$S/w; P=$REPO
R=$P/examples/container.sh
W=$S/w/build/I-meta; cd $W
cp $S/w/aosp/prebuilts/metalava/org/jetbrains/kotlin/kotlin-reflect/2.2.10/kotlin-reflect-2.2.10.jar $S/w/tools/metalava/
CP=$(ls $S/w/tools/metalava/*.jar | tr '\n' ':')$S/w/tools/kotlinc/lib/kotlin-stdlib.jar
$R java -cp "$CP" com.android.tools.metalava.Driver --source-files opal.txt --stubs stubs 2>&1 | grep -v '^	at' | head -40
find stubs -type f | head; f=$(find stubs -name '*.java' | head -1); [ -n "$f" ] && cat "$f"
$R java -cp "$CP" com.android.tools.metalava.Driver main --help 2>&1 | head -400 > $S/tmpI/metalava-main-help.txt
wc $S/tmpI/metalava-main-help.txt
$R java -verbose:class -cp "$CP" com.android.tools.metalava.Driver --source-files opal.txt --stubs stubs2 2>&1 | grep -oE 'metalava/[^/]*\.jar|kotlin-stdlib.jar' | sort | uniq -c
