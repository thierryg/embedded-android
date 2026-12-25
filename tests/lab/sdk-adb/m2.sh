#!/bin/bash
# m2.sh - run metalava for the first time in a container and generate stubs from a signature file
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; export AA_WORK=$S/w; P=$REPO
R=$P/examples/container.sh
W=$S/w/build/I-meta; mkdir -p $W; cd $W
cat > opal.txt <<'T'
// Signature format: 2.0
package android.os {

  public class SystemProperties {
    method @NonNull public static String get(@NonNull String);
    method @NonNull public static String get(@NonNull String, @Nullable String);
    method public static int getInt(@NonNull String, int);
  }

}
T
$R sh -c "/usr/bin/adb version; /usr/bin/fastboot --version; dpkg -l | grep -E 'adb|fastboot|apksigner|mkbootimg|sparse|aapt|zipalign' "
CP=$(ls $S/w/tools/metalava/*.jar | tr '\n' ':')$S/w/tools/kotlinc/lib/kotlin-stdlib.jar
time $R java -cp "$CP" com.android.tools.metalava.Driver --version
$R java -cp "$CP" com.android.tools.metalava.Driver --help | head -120
time $R java -cp "$CP" com.android.tools.metalava.Driver --source-files opal.txt --stubs stubs 2>&1 | head -40
find stubs -type f | head; cat $(find stubs -name '*.java' | head -1)
