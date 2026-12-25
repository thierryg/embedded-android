#!/bin/bash
# sdkindex.sh - list what the repository of the Android SDK offers, with its license.
#
# The same program as sdkindex.py: same options, same output. It never downloads a package:
# most of them are under a license that a person must read and accept first.
# Usage: sdkindex.sh [--index NAME] [--file XML] [--channel N] [--os linux|macosx|windows]
#                    [--urls] [PATTERN]
set -euo pipefail
base=https://dl.google.com/android/repository/
index=repository2-4.xml file='' channel=0 os=linux urls=0
usage() { sed -n '6,7s/^# \{0,1\}//p' "$0" >&2; exit 2; }
while [ $# -gt 0 ]; do
    case $1 in
    --index) index=${2:?}; shift ;;
    --file) file=${2:?}; shift ;;
    --channel) channel=${2:?}; shift ;;
    --os) os=${2:?}; shift ;;
    --urls) urls=1 ;;
    -*) usage ;;
    *) break ;;
    esac
    shift
done
[ $# -le 1 ] || usage
case $channel in [0-3]) ;; *) usage ;; esac
folder=$base
case $index in */*) folder=$base${index%/*}/ ;; esac

# Each record of awk begins after a "<": the name of the tag, its attributes, and its text.
if [ -n "$file" ]; then cat "$file"; else curl -fsS -m 30 "$base$index"; fi | LC_ALL=C awk -v RS='<' \
    -v channel="$channel" -v os="$os" -v urls="$urls" -v folder="$folder" -v pattern="${1:-}" '
# attr(name): value of an attribute of the current tag
function attr(name) {
    if (!match($0, name "=\"[^\"]*\"")) return ""
    return substr($0, RSTART + length(name) + 2, RLENGTH - length(name) - 3)
}
# body(): text between this tag and the next one
function body(    s) { s = $0; sub(/^[^>]*>/, "", s); gsub(/^[ \t\n]+|[ \t\n]+$/, "", s); return s }
BEGIN { split("stable beta dev canary", names, " ") }
/^remotePackage / { path = attr("path"); revision = preview = ""; terms = "none"; n = 0; next }
/^revision>/ { inside = 1; next }
/^\/revision>/ { inside = 0; next }
inside && /^(major|minor|micro)>/ { revision = revision (revision == "" ? "" : ".") body(); next }
inside && /^preview>/ { preview = "-rc" body(); next }
/^uses-license / { terms = attr("ref"); next }
/^channelRef / { c = substr(attr("ref"), 9) + 0; next }
/^archive>/ { n++; host[n] = arch[n] = size[n] = url[n] = ""; next }
/^host-os>/ { host[n] = body(); next }
/^host-arch>/ { arch[n] = body(); next }
/^complete>/ { whole = 1; next }
/^\/complete>/ { whole = 0; next }
whole && /^size>/ { size[n] = body(); next }
whole && /^url>/ { url[n] = body(); next }
/^\/remotePackage>/ {
    if (c > channel || path !~ pattern) next
    for (i = 1; i <= n; i++) {
        if (!(host[i] == "" && arch[i] == "") && !(host[i] == os && (arch[i] == "" || arch[i] == "x64"))) continue
        count++
        printf "%-46s %-13s %-7s %9.1f MB  %s\n", path, revision preview, names[c + 1], size[i] / 1e6, terms
        if (urls) print "    " folder url[i]
    }
}
END { print count + 0 " packages"; exit count ? 0 : 1 }'
