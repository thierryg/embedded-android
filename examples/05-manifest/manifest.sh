#!/bin/bash
# manifest.sh - read a repo manifest, and fetch one directory of AOSP without repo.
#
# Usage: manifest.sh summary FILE           projects, top directories, and groups
#        manifest.sh find FILE PATH         the git project, revision, and URL behind PATH
#        manifest.sh diff OLD NEW           projects added, removed, or moved to a new revision
#        manifest.sh get FILE PATH TARGET   download PATH, at the revision of FILE, into TARGET
#
# Same options and same output as manifest.py. This version reads the XML line by line: it needs
# one element per line, which is how AOSP writes its manifests, and not any possible XML file.
set -euo pipefail
export LC_ALL=C
manifest_url=https://android.googlesource.com/platform/manifest

usage() { sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 1; }

# attribute NAME: the value of one attribute in the XML element read on standard input
attribute() { sed -nE "s/.*[[:space:]]$1=\"([^\"]*)\".*/\1/p" | head -1; }

# element NAME FILE: the text of the first element NAME, on one line
element() { tr '\n' ' ' < "$2" | grep -oE "<$1 [^>]*>" | sed 1q; }

# load FILE: print one line per project, "path|name|revision|fetch|groups"
# [snippet:load]
load() {
    local revision fetch
    revision=$(element default "$1" | attribute revision)
    fetch=$(element remote "$1" | attribute fetch)
    case $fetch in ..) fetch=${manifest_url%/platform/manifest}/ ;; esac
    sed -nE 's/^[[:space:]]*<project ([^>]*)>.*/\1/p' "$1" | awk -v rev="$revision" -v fetch="$fetch" '
        function attr(name,   part) {      # the value of an attribute, or an empty string
            if (!match(" " $0, " " name "=\"[^\"]*\"")) return ""
            part = substr(" " $0, RSTART, RLENGTH)
            return substr(part, length(name) + 4, length(part) - length(name) - 4)
        }
        { path = attr("path"); if (path == "") path = attr("name")
          r = attr("revision"); if (r == "") r = rev
          groups = attr("groups"); gsub(/,/, " ", groups)
          print path "|" attr("name") "|" r "|" fetch "|" groups }'
}
# [/snippet]

# locate FILE PATH: set name, checkout, revision, inside, and url
locate() {
    local list line fetch wanted=${2#/}
    wanted=${wanted%/} checkout=$wanted
    list=$(load "$1")
    until line=$(awk -F'|' -v p="$checkout" '$1 == p { print; found = 1; exit } END { exit !found }' <<<"$list"); do
        [[ $checkout == */* ]] || { echo "manifest.sh: no project contains $2" >&2; exit 1; }
        checkout=${checkout%/*}
    done
    IFS='|' read -r _ name revision fetch _ <<<"$line"
    inside=${wanted#"$checkout"}
    inside=${inside#/}
    url=${fetch%/}/$name/+archive/$revision${inside:+/$inside}.tar.gz
}

# ranking LIMIT: count the lines of standard input, print the most frequent ones
ranking() { sort | uniq -c | sort -k1,1nr -k2 | awk -v n="$1" 'NR <= n { printf "%6d %s\n", $1, $2 }'; }

summary() {
    local list
    list=$(load "$1")
    echo "default revision   $(element default "$1" | attribute revision)"
    echo "projects           $(wc -l <<<"$list")"
    echo "pinned to a commit $(cut -d'|' -f3 <<<"$list" | grep -cE '^[0-9a-f]{40}$' || true)"
    echo "not by default     $(cut -d'|' -f5 <<<"$list" | grep -cw notdefault || true)"
    echo "top directories"
    cut -d'|' -f1 <<<"$list" | cut -d/ -f1 | ranking 8
    echo "groups"
    cut -d'|' -f5 <<<"$list" | tr -s ' ' '\n' | grep . | ranking 5
}

find_path() {
    locate "$1" "$2"
    printf 'project  %s\ncheckout %s\nrevision %s\n' "$name" "$checkout" "$revision"
    printf 'inside   %s\narchive  %s\n' "${inside:-.}" "$url"
}

compare() {
    join -t'|' -a1 -a2 -e - -o 0,1.3,2.3 <(load "$1" | sort -t'|' -k1,1) <(load "$2" | sort -t'|' -k1,1) |
        awk -F'|' '$2 == "-" { print "added    " $1; next }
                   $3 == "-" { print "removed  " $1; next }
                   $2 != $3  { print "changed  " $1 " " substr($2, 1, 12) " -> " substr($3, 1, 12) }'
}

# [snippet:get]
get() {
    locate "$1" "$2"
    mkdir -p "$3"
    curl -fsSL --max-time 60 "$url" | tar -xz --no-same-owner -C "$3"
    echo "$(find "$3" ! -type d | wc -l) files of $name at ${revision:0:12}"
}
# [/snippet]

case ${1:-}:$# in
summary:2) summary "$2" ;;
find:3)    find_path "$2" "$3" ;;
diff:3)    compare "$2" "$3" ;;
get:4)     get "$2" "$3" "$4" ;;
*)         usage ;;
esac
