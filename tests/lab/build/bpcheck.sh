#!/bin/bash
# try the check from the scratchpad
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; E=$REPO/examples/07-androidbp
A=$S/w/aosp
export GOROOT=$S/b/gosdk/go PATH=$S/b/gosdk/go/bin:$PATH GOPATH=$S/b/gopath GOCACHE=$S/b/gocache GOTOOLCHAIN=local GOPROXY=off
d=$S/b/bp; mkdir -p $d
sed -e "s,\.\./\.\./\.\./\.\.,$A,; s,^	\.$,	$A/system/tools/aidl/build," $A/system/tools/aidl/build/go.work > $d/go.work
sed -i "s,^use (,use (\n	$A/external/pogreb\n	$A/external/go-cmp," $d/go.work
sed -i "s,^replace (,replace (\n	github.com/akrylysov/pogreb v0.10.0 => $A/external/pogreb\n	github.com/google/go-cmp v0.0.0 => $A/external/go-cmp," $d/go.work
echo "{\"Replace\": {\"$A/system/tools/aidl/build/opal_test.go\": \"$E/check/opal_test.go\"}}" > $d/overlay.json
export GOWORK=$d/go.work OPAL_TREE=$E/aosp
export OPAL_REPORT=$S/b/bp/report.txt
cd $A/system/tools/aidl/build && go test -p 4 -vet=off -count=1 -overlay $d/overlay.json -run '^TestOpal$' . 2>&1
