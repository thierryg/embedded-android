#!/bin/bash
# mksdk.sh - make an android.jar that also contains our own API, in the way of the build system.
#
# Usage: mksdk.sh build          check the API, then make opal-stubs.jar and android-opal.jar
#        mksdk.sh update-api     accept the present API: write api/current.txt (m update-api)
#        mksdk.sh compat FILE    is the present API compatible with this released one?
#
# metalava runs in the container of the examples. The results go to $AA_WORK/build/10c-sdk.
# OPAL_SRC names another directory of sources.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$here/../env.sh"
run=$here/../container.sh
sdk=$AA_WORK/tools/sdk/public/android.jar
full=$AA_WORK/tools/sdk/module-lib/android.jar # the library itself uses SystemProperties
out=$AA_WORK/build/10c-sdk
api=$here/api
src=$(realpath "${OPAL_SRC:-$here/src/lib}")
released=$(realpath "${2:-/dev/null}")
mkdir -p "$out/lib"
cp "$api"/*.txt "$out/"
cp -r "$src/." "$out/lib/" # the container sees only $AA_WORK
cd "$out"

# metalava ARGS: run the subcommand "main" of metalava
metalava() {
    "$run" java -cp "$("$here/fetch-metalava.sh" --path)$AA_WORK/tools/kotlinc/lib/kotlin-stdlib.jar" \
        com.android.tools.metalava.Driver main "$@" </dev/null
}
sources=$(cd "$src" && find . -name '*.java' | sed 's|^\./|lib/|' | paste -sd,)

# [snippet:extract]
# extract ARGS: read the sources of the library; @hide members do not enter the interface
extract() { metalava --source-files "$sources" --classpath "$full" --format 2.0 "$@"; }

case ${1:-build} in
update-api)
    extract --api new.txt
    cp new.txt "$api/current.txt"
    echo "api/current.txt is up to date" ;;
compat)
    cp "$released" released.txt
    extract --check-compatibility:api:released released.txt && echo "compatible" ;;
build)
    # 1. The signature file in the source must describe the source: this is "m checkapi".
    extract --api new.txt --stubs stubs-opal
    diff current.txt new.txt || { echo "The API changed: run mksdk.sh update-api" >&2; exit 1; }
    # 2. Stubs of the hidden classes, from text alone.
    metalava --source-files hidden.txt --stubs stubs-hidden
    # 3. The stubs become classes, then a copy of the SDK receives them.
    "$run" sh -ec '
        mkdir /tmp/classes
        javac -nowarn -source 17 -target 17 -Xlint:-options -cp "$0" -d /tmp/classes \
            $(find stubs-opal stubs-hidden -name "*.java")
        jar --create --file opal-stubs.jar --date 2026-12-01T00:00:00Z -C /tmp/classes .
        cp "$0" android-opal.jar
        jar --update --file android-opal.jar --date 2026-12-01T00:00:00Z -C /tmp/classes .' "$sdk"
    ls -l opal-stubs.jar android-opal.jar | awk '{ print $5, $NF }' ;;
*)  sed -n '4,6s/^# \{0,1\}//p' "$here/mksdk.sh" >&2; exit 2 ;;
esac
# [/snippet]
