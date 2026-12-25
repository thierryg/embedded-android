#!/bin/bash
# m5.sh - generate API signature and stubs from Java sources, then check compatibility with metalava
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; export AA_WORK=$S/w; P=$REPO
R=$P/examples/container.sh
W=$S/w/build/I-meta; cd $W
CP=$(ls $S/w/tools/metalava/*.jar | tr '\n' ':')$S/w/tools/kotlinc/lib/kotlin-stdlib.jar
ml() { $R java -cp "$CP" com.android.tools.metalava.Driver "$@" 2>&1 | grep -v '^	at' | head -${N:-20}; }
rm -rf s1 s3; ml main --source-files opal.txt --stubs s1 --include-annotations; cat s1/android/os/SystemProperties.java
mkdir -p src/org/example/opal
cat > src/org/example/opal/OpalInfo.java <<'J'
package org.example.opal;
import android.os.SystemProperties;
/** Reads the identity of the product. */
public final class OpalInfo {
    private OpalInfo() {}
    /** Name of the product. @return never null */
    public static String getProduct() { return SystemProperties.get("ro.product.name"); }
    /** For the tests of the vendor only. @hide */
    public static String getHardware() { return SystemProperties.get("ro.hardware"); }
}
J
ml main --source-files src/org/example/opal/OpalInfo.java --classpath $S/w/tools/sdk/module-lib/android.jar --api api.txt --stubs s3 --format 2.0
cat api.txt s3/org/example/opal/OpalInfo.java
ls $S/w/tools/sdk/module-lib/ | head -3; unzip -l $S/w/tools/sdk/module-lib/android.jar | grep -E 'android/os/(SystemProperties|ServiceManager|ServiceSpecific)'; unzip -l $S/w/tools/sdk/public/android.jar | grep -cE class
sed 's/getProduct/getProduct2/' src/org/example/opal/OpalInfo.java > /tmp/x.$$; mkdir -p src2/org/example/opal; mv /tmp/x.$$ src2/org/example/opal/OpalInfo.java
ml main --source-files src2/org/example/opal/OpalInfo.java --classpath $S/w/tools/sdk/module-lib/android.jar --check-compatibility:api:released api.txt
