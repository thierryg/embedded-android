#!/bin/bash
# publish.sh - publish the JAR and the AAR in a Maven repository, a directory: bin/repository.
#
# Usage: publish.sh          then ./check-gradle.sh lets Gradle read the result
#
# The plugin maven-publish of Gradle writes the same files. A repository on a server is the same
# tree behind HTTPS; the publication is then a series of PUT requests, or an upload of the tree.
set -euo pipefail
cd "$(dirname "$0")"
[ -f bin/greeting-ui-1.aar ] || ./build.sh
root=bin/repository
rm -rf bin/repository
GROUP=org.example.greeting

# put FILE: copy the standard input to FILE, with its checksums
put() {
    mkdir -p "$(dirname "$1")"
    cat > "$1"
    local kind
    for kind in md5 sha1 sha256 sha512; do ${kind}sum "$1" | cut -d' ' -f1 | tr -d '\n' > "$1.$kind"; done
}
# [snippet:pom]
# pom NAME VERSION PACKAGING [DEPENDENCY VERSION]: the description that every tool reads.
# The scope "compile" is transitive: whoever compiles against NAME also sees DEPENDENCY.
pom() {
    echo '<?xml version="1.0" encoding="UTF-8"?>
<project xmlns="http://maven.apache.org/POM/4.0.0">
  <!-- do_not_remove: published-with-gradle-metadata -->
  <modelVersion>4.0.0</modelVersion>'
    printf '  <%s>%s</%s>\n' groupId $GROUP groupId artifactId "$1" artifactId \
        version "$2" version packaging "$3" packaging
    echo '  <licenses><license><name>Apache-2.0</name></license></licenses>'
    [ $# -lt 5 ] || echo "  <dependencies><dependency>
    <groupId>$GROUP</groupId><artifactId>$4</artifactId>
    <version>$5</version><scope>compile</scope>
  </dependency></dependencies>"
    echo '</project>'
}
# [/snippet]
# [snippet:module]
# module NAME VERSION FILE TYPE [DEPENDENCY VERSION]: the metadata of Gradle, more precise. A
# variant is chosen by its attributes: "api" to compile, "runtime" to package.
module() {
    local dependencies= usage separator=
    [ $# -lt 6 ] || dependencies="\"dependencies\": [{\"group\": \"$GROUP\", \"module\": \"$5\",
        \"version\": {\"requires\": \"$6\"}}], "
    echo "{ \"formatVersion\": \"1.1\",
  \"component\": {\"group\": \"$GROUP\", \"module\": \"$1\", \"version\": \"$2\"},
  \"variants\": ["
    for usage in api runtime; do
        echo "    $separator{ \"name\": \"${usage}Elements\", \"attributes\": {
        \"org.gradle.category\": \"library\", \"org.gradle.dependency.bundling\": \"external\",
        \"org.gradle.libraryelements\": \"$4\", \"org.gradle.usage\": \"java-$usage\"},
      $dependencies\"files\": [{\"name\": \"$1-$2.$4\", \"url\": \"$1-$2.$4\",
        \"size\": $(stat -c %s "$3"), \"sha256\": \"$(sha256sum "$3" | cut -d' ' -f1)\"}] }"
        separator=,
    done
    echo "  ] }"
}
# [/snippet]
# publish NAME VERSION FILE TYPE [DEPENDENCY VERSION]
publish() {
    local base=$root/${GROUP//.//}/$1
    put "$base/$2/$1-$2.$4" < "$3"
    pom "$1" "$2" "$4" "${@:5}" | put "$base/$2/$1-$2.pom"
    module "$@" | put "$base/$2/$1-$2.module"
    # The list of the versions, for those who ask for "the latest" or for a range
    { echo "<metadata><groupId>$GROUP</groupId><artifactId>$1</artifactId><versioning>"
      echo "  <latest>$2</latest><release>$2</release><versions>"
      find "$base" -mindepth 1 -maxdepth 1 -type d -printf '    <version>%f</version>\n' | sort
      echo "  </versions><lastUpdated>$(date -u +%Y%m%d%H%M%S)</lastUpdated></versioning></metadata>"
    } | put "$base/maven-metadata.xml"
}

publish greeting 1.0.0 bin/greeting-1.jar jar
publish greeting 1.1.0 bin/greeting-2.jar jar
publish greeting-ui 1.0.0 bin/greeting-ui-1.aar aar greeting 1.0.0
find bin/repository -type f ! -name '*.md5' ! -name '*.sha*' -printf '%7s %p\n' | sort -k2
