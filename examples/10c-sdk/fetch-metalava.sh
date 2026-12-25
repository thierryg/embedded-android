#!/bin/bash
# fetch-metalava.sh - download metalava, the tool of AOSP that turns APIs into stubs, from Maven.
#
# Usage: fetch-metalava.sh            fetch the jars of metalava.lock into $AA_WORK/tools/metalava
#        fetch-metalava.sh --check    say what is missing or different, download nothing
#        fetch-metalava.sh --path     print the class path
#
# Each jar is compared with its SHA-256: a file that changed on a server is refused.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$here/../env.sh"
dir=$AA_WORK/tools/metalava
repos=(https://dl.google.com/dl/android/maven2 https://repo1.maven.org/maven2)

# same SUM FILE: is this file present, with this SHA-256?
same() { [ -s "$2" ] && [ "$(sha256sum "$2" | cut -d' ' -f1)" = "$1" ]; }

# [snippet:maven]
# fetch SUM GROUP ARTIFACT VERSION: group:artifact:version is only a path on the server
fetch() {
    local sum=$1 file=$3-$4.jar repo
    same "$sum" "$dir/$file" && return
    for repo in "${repos[@]}"; do
        curl -fsSL --retry 2 -o "$dir/$file.part" "$repo/${2//.//}/$3/$4/$file" 2>/dev/null || continue
        same "$sum" "$dir/$file.part" || { echo "$file: wrong SHA-256 from $repo" >&2; return 1; }
        mv "$dir/$file.part" "$dir/$file"
        echo "$file"
        return
    done
    echo "$file: not found" >&2
    return 1
}
# [/snippet]

# list: print SUM GROUP ARTIFACT VERSION for each line of the lock file
list() { sed -E '/^#/d; s/:/ /g' "$here/metalava.lock"; }

case ${1:-} in
--path) list | while read -r _ _ artifact version; do printf '%s:' "$dir/$artifact-$version.jar"; done; echo ;;
--check) list | { bad=0; while read -r sum _ artifact version; do
        same "$sum" "$dir/$artifact-$version.jar" || { echo "missing $artifact-$version.jar"; bad=1; }
    done; exit $bad; } ;;
"") mkdir -p "$dir"
    list | while read -r sum group artifact version; do fetch "$sum" "$group" "$artifact" "$version"; done
    echo "metalava is in $dir" ;;
*)  sed -n '4,6s/^# \{0,1\}//p' "$0" >&2; exit 2 ;;
esac
