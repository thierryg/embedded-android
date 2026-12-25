#!/bin/bash
# run.sh - analyze the modules of ../aosp with the true Soong, compiled from its sources
#
# Usage: run.sh --fetch     download the sources of Soong (60 MB), Go, and bpfmt into $AA_WORK
#        run.sh             print, for each module of ../aosp, the files that it installs
#        run.sh androidmk FILE     convert an Android.mk with the converter of AOSP
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../../env.sh"
tree=$AA_WORK/aosp
tools=$AA_WORK/tools
branch=refs/heads/android17-qpr2-release
git=https://android.googlesource.com
GO_VERSION=go1.27.5
BT_REV=e140418eb4753f83275e36ab4490d4724dea3e0e      # platform/prebuilts/build-tools
aidl=system/tools/aidl/build
projects="build/blueprint:build/blueprint build/soong:build/soong external/pogreb:external/pogreb
    external/go-cmp:external/go-cmp external/golang-protobuf:external/golang-protobuf
    external/starlark-go:external/starlark-go system/tools/aidl:system/tools/aidl"

# One archive per git project, without its history; only what is missing
fetch() {
    local project
    for project in $projects; do
        [ -d "$tree/${project#*:}" ] && continue
        mkdir -p "$tree/${project#*:}.part"
        curl -fsSL "$git/platform/${project%:*}/+archive/$branch.tar.gz" |
            tar -xz -C "$tree/${project#*:}.part"
        mv "$tree/${project#*:}.part" "$tree/${project#*:}"
    done
    mkdir -p "$tools/bin"
    [ -d "$tools/go" ] || curl -fsSL "https://go.dev/dl/$GO_VERSION.linux-amd64.tar.gz" | tar -xz -C "$tools"
    if [ ! -x "$tools/bin/bpfmt" ]; then
        curl -fsSL "$git/platform/prebuilts/build-tools/+/$BT_REV/linux-x86/bin/bpfmt?format=TEXT" |
            base64 -d > "$tools/bin/bpfmt"
        chmod +x "$tools/bin/bpfmt"
    fi
}
if [ "${1:-}" = --fetch ]; then fetch; exit; fi
[ -d "$tools/go" ] && [ -d "$tree/$aidl" ] && [ -d "$tree/external/pogreb" ] || {
    echo "run.sh: the sources of Soong are missing, call: run.sh --fetch" >&2
    exit 2
}

# Go works offline, with its own cache, in a workspace that joins the projects.
export GOROOT=$tools/go PATH=$tools/go/bin:$PATH GOTOOLCHAIN=local GOPROXY=off GOFLAGS=
export GOPATH=$AA_WORK/build/go GOCACHE=$AA_WORK/build/gocache GOWORK=$AA_WORK/build/soong.work
mkdir -p "$AA_WORK/build"
cat > "$GOWORK" <<EOF
go 1.25
use (
$(printf '    %s\n' "$tree"/{build/blueprint,build/soong,external/{pogreb,go-cmp,golang-protobuf,starlark-go},$aidl})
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
EOF
if [ "${1:-}" = androidmk ]; then
    file=$(realpath "$2")
    cd "$tree/build/soong"
    exec go run -p 4 ./androidmk/cmd "$file"
fi

# The overlay adds opal_test.go to the package of aidl_interface without writing in the tree.
overlay=$AA_WORK/build/soong-overlay.json
echo "{\"Replace\": {\"$tree/$aidl/opal_test.go\": \"$here/opal_test.go\"}}" > "$overlay"
export OPAL_TREE=${OPAL_TREE:-$here/../aosp} OPAL_REPORT=$AA_WORK/build/opal-report.txt
cd "$tree/$aidl"
if go test -p 4 -vet=off -count=1 -overlay "$overlay" -run '^TestOpal$' . > "$OPAL_REPORT.log" 2>&1; then
    cat "$OPAL_REPORT"
else
    cat "$OPAL_REPORT.log"
    exit 1
fi
