#!/bin/bash
# loaded.sh - list which jar files metalava really loads classes from, with java -verbose:class
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
. $LAB/tmpI/env
W=$S/w/build/I-meta; cd $W
CP=$(ls $S/w/tools/metalava/*.jar | tr '\n' ':')$S/w/tools/kotlinc/lib/kotlin-stdlib.jar
{ $R java -verbose:class -cp "$CP" com.android.tools.metalava.Driver main --source-files opal.txt --stubs s1 --include-annotations
$R java -verbose:class -cp "$CP" com.android.tools.metalava.Driver main --source-files src/org/example/opal/OpalInfo.java --classpath $S/w/tools/sdk/module-lib/android.jar --api api.txt --stubs s3 --format 2.0
$R java -verbose:class -cp "$CP" com.android.tools.metalava.Driver main --source-files src2/org/example/opal/OpalInfo.java --classpath $S/w/tools/sdk/module-lib/android.jar --check-compatibility:api:released api.txt; } 2>&1 </dev/null | grep -oE 'source: file:[^ ]*\.jar' | sort | uniq -c | sed 's#/tmp/.*/##'
