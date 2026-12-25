#!/bin/bash
# check-aosp.sh - analyze aosp/Android.bp with the real Soong, compiled from its sources.
#
# The sources of Soong and the Go compiler come from ../07-androidbp/check/run.sh --fetch.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../env.sh"
tree=$AA_WORK/aosp
if [ ! -d "$AA_WORK/tools/go" ] || [ ! -d "$tree/external/pogreb" ]; then
    echo "check-aosp.sh: call ../07-androidbp/check/run.sh --fetch first" >&2
    exit 2
fi
work=$AA_WORK/build/04b-soong
mkdir -p "$work"
export GOROOT=$AA_WORK/tools/go GOTOOLCHAIN=local GOPROXY=off GOFLAGS=
export GOPATH=$AA_WORK/build/go GOCACHE=$AA_WORK/build/gocache GOWORK=$work/go.work
export PATH=$GOROOT/bin:$PATH
# Go works offline, in a workspace that joins the projects.
cat > "$GOWORK" <<END
go 1.25
use (
$(printf '    %s\n' "$tree"/{build/blueprint,build/soong,external/{pogreb,go-cmp,golang-protobuf,starlark-go}})
)
replace (
    android/soong v0.0.0 => $tree/build/soong
    github.com/google/blueprint v0.0.0 => $tree/build/blueprint
    github.com/akrylysov/pogreb v0.10.0 => $tree/external/pogreb
    github.com/google/go-cmp v0.0.0 => $tree/external/go-cmp
    github.com/golang/protobuf v0.0.0 => $tree/external/golang-protobuf
    google.golang.org/protobuf v0.0.0 => $tree/external/golang-protobuf
    go.starlark.net v0.0.0 => $tree/external/starlark-go
)
END
echo "{\"Replace\": {\"$tree/build/soong/java/greeting_test.go\": \"$here/aosp/greeting_test.go\"}}" > "$work/overlay.json"
export GREETING=$here REPORT=$work/report.txt
cd "$tree/build/soong/java"
if go test -p 4 -vet=off -count=1 -overlay "$work/overlay.json" -run '^TestGreeting$' . > "$work/log.txt" 2>&1; then
    cat "$REPORT"
else
    cat "$work/log.txt"
    exit 1
fi
