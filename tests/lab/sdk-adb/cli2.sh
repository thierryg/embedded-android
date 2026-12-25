#!/bin/bash
# cli2.sh - print the help of each subcommand of the new android command line tool
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; export AA_WORK=$S/w; P=$REPO; R=$P/examples/container.sh
T=$S/w/tools/cmdline-tools-I; file $T/bin/android; ls -la $T/bin/android
cd $S/w/build
for t in "--help" "--version" "sdk --help" "sdk list --help" "sdk install --help" "emulator --help" "run --help" "docs --help" "describe --help" "screen --help" "layout --help" "create --help" "skills --help" "update --help"; do echo "=== android $t"; timeout 60 $R env ANDROID_HOME=/tmp/sdk $T/bin/android $t 2>&1 </dev/null | head -60; done
mkdir -p $S/w/build/fakesdk/cmdline-tools; 
