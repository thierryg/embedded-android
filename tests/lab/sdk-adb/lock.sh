#!/bin/bash
# lock.sh - write metalava.lock with the SHA-256 of each jar, then test fetch-metalava.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
. $LAB/tmpI/env; cd $P/examples/10c-sdk
cat > metalava.lock <<'X'
# metalava.lock - metalava and the libraries that it loads: SHA-256, then group:artifact:version.
# fetch-metalava.sh reads this list. All are open source, and come from
# https://dl.google.com/dl/android/maven2 or https://repo1.maven.org/maven2.
X
m() { local sha=$(sha256sum $S/w/tools/metalava/$1 | cut -d' ' -f1); echo "$sha $2" >> metalava.lock; }
m metalava.jar com.android.tools.metalava:metalava:1.0.0-alpha16
for x in metalava-model metalava-model-psi metalava-model-source metalava-model-text metalava-model-turbine metalava-reporter; do m $x.jar com.android.tools.metalava:$x:1.0.0-alpha16; done
L=32.4.0-alpha02
m intellij-core-$L.jar com.android.tools.external.com-intellij:intellij-core:$L
m kotlin-compiler-$L.jar com.android.tools.external.com-intellij:kotlin-compiler:$L
m uast-$L.jar com.android.tools.external.org-jetbrains:uast:$L
m common-$L.jar com.android.tools:common:$L
for x in lint lint-api lint-checks lint-gradle; do m $x-$L.jar com.android.tools.lint:$x:$L; done
m manifest-merger-$L.jar com.android.tools.build:manifest-merger:$L
m collection-jvm-1.6.0.jar androidx.collection:collection-jvm:1.6.0
m tracing-desktop-2.0.0-alpha08.jar androidx.tracing:tracing-desktop:2.0.0-alpha08
m tracing-wire-desktop-2.0.0-alpha08.jar androidx.tracing:tracing-wire-desktop:2.0.0-alpha08
m clikt-jvm-3.5.3.jar com.github.ajalt.clikt:clikt-jvm:3.5.3
m guava-33.4.0-jre.jar com.google.guava:guava:33.4.0-jre
for x in annotations core databind; do m jackson-$x-2.15.0.jar com.fasterxml.jackson.core:jackson-$x:2.15.0; done
m jackson-dataformat-xml-2.15.0.jar com.fasterxml.jackson.dataformat:jackson-dataformat-xml:2.15.0
m jackson-module-kotlin-2.15.0.jar com.fasterxml.jackson.module:jackson-module-kotlin:2.15.0
m kotlin-reflect-2.2.10.jar org.jetbrains.kotlin:kotlin-reflect:2.2.10
wc -l metalava.lock
export AA_WORK=$S/tmpI/mv; time ./fetch-metalava.sh; ./fetch-metalava.sh --check && echo all present; du -sh $S/tmpI/mv
