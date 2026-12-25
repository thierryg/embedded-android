#!/bin/bash
# check-gradle.sh - let Gradle resolve the libraries of bin/repository, without the Android plugin.
#
# Usage: check-gradle.sh [DIRECTORY_OF_GRADLE]
#
# Without an argument, it downloads Gradle (140 MB) into $AA_WORK/tools, and does not remove it.
# The build has two modules that ask for different versions of greeting: Gradle must choose one.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../env.sh"
VERSION=9.9.4
gradle=${1:-$AA_WORK/tools/gradle-$VERSION}
[ -d "$here/bin/repository" ] || "$here/publish.sh" >/dev/null
if [ ! -x "$gradle/bin/gradle" ]; then
    curl -fsSL -o "$AA_WORK/tools/gradle.zip" "https://services.gradle.org/distributions/gradle-$VERSION-bin.zip"
    unzip -q "$AA_WORK/tools/gradle.zip" -d "$AA_WORK/tools"
    rm "$AA_WORK/tools/gradle.zip"
fi
work=$AA_WORK/build/04b-gradle
rm -rf "$AA_WORK/build/04b-gradle"
mkdir -p "$work"
cp -r "$here/bin/repository" "$work/"
echo 'rootProject.name = "client"' > "$work/settings.gradle"
# [snippet:gradle]
cat > "$work/build.gradle" <<'END'
plugins { id 'java-library' }
repositories { maven { url = uri('repository') } }
dependencies {
    implementation 'org.example.greeting:greeting-ui:1.0.0'     // brings greeting 1.0.0
    implementation 'org.example.greeting:greeting:1.1.0'        // the other request
}
// Gradle asks for the variant "jar". The Android plugin adds such a rule: an AAR will do too.
class AarToo implements AttributeCompatibilityRule<LibraryElements> {
    void execute(CompatibilityCheckDetails<LibraryElements> details) {
        if (details.producerValue.name == 'aar') details.compatible()
    }
}
dependencies.attributesSchema.attribute(LibraryElements.LIBRARY_ELEMENTS_ATTRIBUTE) {
    compatibilityRules.add(AarToo)
}
tasks.register('files') {
    def files = configurations.runtimeClasspath.incoming.artifactView { lenient = true }.files
    doLast { files.each { println "file $it.name" } }
}
END
# [/snippet]
cd "$work"
"$here/../container.sh" env GRADLE_USER_HOME="$work/home" "$gradle/bin/gradle" --offline --no-daemon \
    --console=plain -q dependencies --configuration runtimeClasspath files
rm -rf "$AA_WORK/build/04b-gradle"
