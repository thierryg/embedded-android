#!/bin/bash
# mapstub.sh - make the source of a stub library from a .map.txt, as the NDK is made.
#
# The same program as mapstub.py: same options, same files, same messages.
# Usage: mapstub.sh [--api N] [--arch ARCH] [--llndk] [--apex] [--systemapi] [--no-ndk] MAP OUT
set -euo pipefail
usage() { sed -n '5s/^# Usage: //p' "$0" >&2; exit 2; }
api=10000 arch=arm64 llndk=0 apex=0 systemapi=0 nondk=0
while [ $# -gt 0 ]; do
    case $1 in
    --api) api=${2:?}; shift ;;
    --arch) arch=${2:?}; shift ;;
    --llndk) llndk=1 ;;
    --apex) apex=1 ;;
    --systemapi) systemapi=1 ;;
    --no-ndk) nondk=1 ;;
    -*) usage ;;
    *) break ;;
    esac
    shift
done
[ $# = 2 ] || usage
map=$1 out=$2
[ -r "$map" ] || { echo "mapstub: cannot read $map" >&2; exit 1; }

# awk prints one line per result, "file text"; nothing is written before the end of the map.
result=$(awk -v map="$map" -v api="$api" -v arch="$arch" -v llndk="$llndk" -v apex="$apex" \
    -v systemapi="$systemapi" -v nondk="$nondk" '
function fail(text) { print "e mapstub: " text; failed = 1; exit }
function trim(s) { gsub(/^[ \t\r]+|[ \t\r]+$/, "", s); return s }
# level(text): convert an API level, a number or a name, into a number
function level(s) {
    if (s ~ /^[0-9]+$/) return s + 0
    if (!(s in code)) fail("unknown API level: " s)
    return code[s]
}
# in_api(tags): does a symbol with these tags exist for this architecture and level?
function in_api(tags,    t, n, i, arches, mine, common, own, gone) {
    n = split(tags, t, " "); common = 0; own = -1; gone = 10001
    for (i = 1; i <= n; i++) {
        if (t[i] ~ /^(arm|arm64|riscv64|x86|x86_64)$/) { arches = 1; if (t[i] == arch) mine = 1 }
        else if (t[i] ~ /^introduced=/) common = level(substr(t[i], 12))
        else if (index(t[i], "introduced-" arch "=") == 1) own = level(substr(t[i], length(arch) + 13))
        else if (t[i] ~ /^llndk-deprecated=/) gone = level(substr(t[i], 18))
    }
    if (arches && !mine) return 0
    if (api < (own >= 0 ? own : common)) return 0
    return !(llndk && api >= gone)
}
# has(tags, name): is this word among the tags?
function has(tags, name) { return index(" " tags " ", " " name " ") > 0 }
function in_llndk(tags) { return has(tags, "llndk") || tags ~ /(^| )llndk-deprecated=/ }
function moded(tags) { return in_llndk(tags) || has(tags, "apex") || has(tags, "systemapi") }
# wanted(tags): does this block or symbol belong to the requested surface?
function wanted(tags) {
    if (has(tags, "platform-only") || has(tags, "draft")) return 0
    if (moded(tags)) {
        if ((apex && has(tags, "apex")) || (systemapi && has(tags, "systemapi"))) return 1
        if (!(llndk && in_llndk(tags))) return 0
    }
    return in_api(tags)
}
BEGIN {
    # Names of versions that the tags may use, as in build/soong/android/api_levels.go
    n = split("G 9 I 14 J 16 J-MR1 17 J-MR2 18 K 19 L 21 L-MR1 22 M 23 N 24 N-MR1 25 O 26 O-MR1 27 " \
        "P 28 Q 29 R 30 S 31 S-V2 32 Tiramisu 33 UpsideDownCake 34 VanillaIceCream 35 Baklava 36 " \
        "CinnamonBun 37 CANARY 10000 current 10000", names, " ")
    for (i = 1; i < n; i += 2) code[names[i]] = names[i + 1]
    api = level(api)
}
{
    hash = index($0, "#"); text = trim(hash ? substr($0, 1, hash - 1) : $0)
    tags = hash ? substr($0, hash + 1) : ""; gsub(/[ \t\r]+/, " ", tags); tags = trim(tags)
}
text == "" { next }
text ~ /^extern "C\+\+"/ { cpp = 1; next }
text ~ /\{$/ {
    name = trim(substr(text, 1, length(text) - 1)); inside = 1; visible = 1; n = 0
    use = name !~ /_(PRIVATE|PLATFORM)$/ && wanted(tags); next
}
!inside { fail(map ":" NR ": unexpected text at top level: " text) }
text ~ /^\}/ {
    if (text !~ /;$/) fail(map ":" NR ": expected ; after the block")
    if (cpp) { cpp = 0; next }
    base = trim(substr(text, 2, length(text) - 2)); inside = 0
    if (n) { print "m " name " {"; print "m     global:" }
    for (i = 1; i <= n; i++) print "m         " kept[i] ";"
    if (n) print "m }" (base == "" ? "" : " " base) ";"
    next
}
cpp { next }
text ~ /:/ { visible = text ~ /^global *:/; next }
!visible { next }
text !~ /;$/ || text ~ /\*/ { fail(map ":" NR ": not a symbol: " text) }
!use || (nondk && !moded(tags)) || !wanted(tags) { next }
{
    symbol = kept[++n] = substr(text, 1, length(text) - 1); count++
    if (seen[symbol]++ == 1) print "t " symbol
    weak = has(tags, "weak") ? "__attribute__((weak)) " : ""
    print "c " weak (has(tags, "var") ? "int " symbol " = 0;" : "void " symbol "() {}")
    print "l " symbol
}
END {
    if (!failed && inside) fail(map ": the last block is not closed")
    if (!failed) print "n " count + 0
}' "$map")
part() { sed -n "s/^$1 //p" <<<"$result"; }
error=$(part e)
[ -z "$error" ] || { echo "$error" >&2; exit 1; }
twice=$(part t | LC_ALL=C sort | paste -sd, | sed 's/,/, /g')
[ -z "$twice" ] || { echo "mapstub: defined several times: $twice" >&2; exit 1; }
part c > "$out.c"
part m > "$out.map"
{ echo "[abi_symbol_list]"; part l; } > "$out.list"
echo "$(part n) symbols"
