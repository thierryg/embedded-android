#!/bin/bash
# public.sh - ask the public servers of Android: what exists, and one file of it.
#
# Usage: public.sh projects [PATTERN]             projects of android.googlesource.com
#        public.sh tags PROJECT PATTERN           tags of a project, for example 'android-17*'
#        public.sh file PROJECT REF PATH          print one file, without a clone
#        public.sh dir PROJECT REF PATH DEST      unpack one directory of a project
#        public.sh build [BRANCH]                 last good builds of ci.android.com
#        public.sh artifact BUILD TARGET FILE     print one artifact of a build
#        public.sh maven GROUP:ARTIFACT           last release, its license, and its address
#        public.sh kernel [BRANCH]                certified and other GKI builds (android17-6_18)
#
# Everything here is served without an account and without a license to accept. The components
# that need one (packages of the SDK, GSI, images of Pixel devices) are left out on purpose.
set -euo pipefail
git=https://android.googlesource.com
ci=https://ci.android.com/builds

# get URL: fail on an HTTP error, follow redirections
get() { curl -fsSL --retry 2 --max-time "${TIMEOUT:-60}" "$1"; }

# [snippet:source]
projects() { get "$git/?format=TEXT" | awk '{ print $NF }' | grep -E -- "${1:-.}"; }
tags()     { git ls-remote --tags --refs "$git/$1" "$2" | sed 's|.*refs/tags/||'; }
file()     { get "$git/$1/+/$2/$3?format=TEXT" | base64 -d; }
dir()      { mkdir -p "$4" && get "$git/$1/+archive/$2/$3.tar.gz" | tar -xz -C "$4"; }
# [/snippet]

# [snippet:ci]
build() {
    { get "$ci/branches/${1:-aosp-android-latest-release}/status.json"; echo; } | tr '{' '\n' |
        sed -n 's/.*"last_known_good_build":"\([0-9]*\)".*"name":"\([^"]*\)".*/\1 \2/p'
}
artifact() { get "$ci/submitted/$1/$2/latest/raw/$3"; }
# [/snippet]

# [snippet:maven]
maven() {
    local path version base
    path=$(tr '.:' '//' <<<"${1%%:*}:")${1#*:}
    for base in https://dl.google.com/dl/android/maven2 https://repo1.maven.org/maven2; do
        version=$(get "$base/$path/maven-metadata.xml" 2>/dev/null |
            sed -n 's|.*<release>\(.*\)</release>.*|\1|p') || continue
        echo "$1:$version"
        get "$base/$path/$version/${1#*:}-$version.pom" | tr -d '\n' |
            grep -oE '<license>[^<]*<name>[^<]*' | sed 's/.*<name>/license: /'
        echo "$base/$path/$version/"
        return
    done
    echo "public.sh: $1 is in neither repository" >&2
    return 1
}
# [/snippet]

kernel() {
    get "https://source.android.com/docs/core/architecture/kernel/gki-${1:-android17-6_18}-release-builds" |
        grep -oE "$ci/submitted/[0-9]+/kernel_aarch64/latest" | sort -u
}

command=${1:-help}
[ $# = 0 ] || shift
case $command:$# in
projects:[01] | tags:2 | file:3 | dir:4 | build:[01] | artifact:3 | maven:1 | kernel:[01]) "$command" "$@" ;;
*) sed -n '4,11s/^# \{0,1\}//p' "$0" >&2; exit 2 ;;
esac
