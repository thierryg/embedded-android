#!/bin/bash
# checkapi.sh - which changes of an AIDL interface are compatible? The compiler answers.
#
# Usage: checkapi.sh
#
# The script dumps the API of aidl/, as "m NAME-freeze-api" does in the source tree, then makes
# one change at a time in a copy, and calls "aidl --checkapi" as the build does.
set -u
cd "$(dirname "$0")" && . ../env.sh
aidl=$AA_WORK/tools/bin/aidl
[ -x "$aidl" ] || { echo "checkapi.sh: $aidl does not exist, run make first" >&2; exit 1; }
mkdir -p "$AA_WORK/build" && work=$(mktemp -d "$AA_WORK/build/checkapi.XXXXXX") || exit 1
trap 'rm -r "$work"' EXIT
pkg=org/example/opal

# dump SOURCE TARGET: the API of the .aidl files of a directory, without comments
dump() { "$aidl" --dumpapi --structured -I "$1" --out="$2" "$1"/$pkg/*.aidl; }

# try TEXT FILE SED-EXPRESSION: change one file and compare with the frozen version
try() {
    rm -rf "$work/new" "$work/new-api"
    cp -r aidl "$work/new"
    sed -i "$3" "$work/new/$pkg/$2"
    dump "$work/new" "$work/new-api"
    if message=$("$aidl" --checkapi=compatible "$work/v1" "$work/new-api" 2>&1); then
        echo "compatible    $1"
    else
        echo "INCOMPATIBLE  $1"
        grep -o 'ERROR: .*' <<<"$message" | head -1 | sed 's/^ERROR: [^ ]*: //' |
            fold -s -w 76 | sed 's/^/              /'
    fi
}

dump aidl "$work/v1"
try "a new method at the end" IMeter.aidl 's/^}$/    void reset();\n}/'
try "a new method in the middle" IMeter.aidl 's/^    Sample read/    void reset();\n    Sample read/'
try "a parameter with another type" IMeter.aidl 's/int periodMs/long periodMs/'
try "oneway is removed: NOT DETECTED" ISampleListener.aidl 's/^oneway //'
try "a new constant" IMeter.aidl 's/^}$/    const int ERROR_BUSY = 2;\n}/'
try "a new field at the end, with a default" Sample.aidl 's/^}$/    int quality = 100;\n}/'
try "a new field, enumeration with a 0" Sample.aidl 's/^}$/    Unit other;\n}/'
try "a new field that has no default" Sample.aidl 's/^}$/    IBinder other;\n}/'
try "a field is removed" Sample.aidl '/timeNs/d'
try "a new value of an enumeration" Unit.aidl 's/^}$/    VOLT = 3,\n}/'
try "an annotation is removed" Sample.aidl 's/@nullable //'
