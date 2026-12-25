#!/bin/bash
# repos.sh - list, count, and compare the git repositories of Android.
#
# Usage: repos.sh fetch server FILE           save the names of all the public repositories
#        repos.sh fetch REPO:BRANCH FILE      save a manifest: platform/manifest:android-latest-release
#        repos.sh groups FILE [DEPTH]         count the repositories by directory (default depth: 2)
#        repos.sh only A B                    names that are in A and not in B
#        repos.sh compare A B                 the same in both directions, counted by directory
#        repos.sh cover SERVER MANIFEST...    what each manifest adds, and what no manifest uses
#        repos.sh appendix MANIFEST SERVER TEMPLATE GROUPS    the complete list, in Markdown
#
# FILE, A, and B are either a manifest of `repo`, or the list of a server, one name per line.
# Same options and same output as repos.py.
set -euo pipefail
export LC_ALL=C
server=https://android.googlesource.com

usage() { sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 1; }

# [snippet:load]
# projects FILE: one line "path name" per project of a manifest, or per name of a server list
projects() {
    if [ "$(head -c 1 "$1")" != "<" ]; then awk '{ print $1, $1 }' "$1"; return; fi
    tr '\n' ' ' < "$1" | sed 's/<!--[^>]*-->//g' | grep -oE '<project [^>]*>' | awk '
        function attr(name) {              # the value of an attribute, or an empty string
            if (!match($0, "[ \t]" name "=\"[^\"]*\"")) return ""
            return substr($0, RSTART + length(name) + 3, RLENGTH - length(name) - 4)
        }
        { path = attr("path"); if (path == "") path = attr("name"); print path, attr("name") }'
}
# [/snippet]

# names FILE: the names, sorted, each one once
names() { projects "$1" | cut -d' ' -f2 | sort -u; }

# [snippet:fetch]
fetch() {
    if [ "$1" = server ]; then
        curl -fsS --max-time 120 "$server/?format=TEXT" > "$2"
    else                                   # gitiles sends the content of a file in base64
        curl -fsS --max-time 120 "$server/${1%:*}/+/refs/heads/${1#*:}/default.xml?format=TEXT" |
            base64 -d > "$2"
    fi
    echo "$(names "$2" | wc -l) repositories in $(basename "$2")"
}
# [/snippet]

# ranking DEPTH [LIMIT]: count the names of standard input by directory, the largest first
ranking() {
    awk -F/ -v depth="$1" 'NF {
        n = NF > 1 ? NF - 1 : 1; if (n > depth) n = depth
        group = $1; for (i = 2; i <= n; i++) group = group "/" $i
        count[group]++ } END { for (g in count) print count[g], g }' |
        sort -k1,1nr -k2 | awk -v limit="${2:-0}" '!limit || NR <= limit { printf "%6d %s\n", $1, $2 }'
}

groups() {
    printf '%6d repositories\n' "$(names "$1" | wc -l)"
    names "$1" | ranking "${2:-2}"
}

only() { comm -23 <(names "$1") <(names "$2"); }

compare() {
    printf '%6d in both\n' "$(comm -12 <(names "$1") <(names "$2") | wc -l)"
    printf '%6d only in %s\n' "$(only "$1" "$2" | wc -l)" "$(basename "$1")"
    only "$1" "$2" | ranking 2 10
    printf '%6d only in %s\n' "$(only "$2" "$1" | wc -l)" "$(basename "$2")"
    only "$2" "$1" | ranking 2 10
}

# [snippet:cover]
cover() {
    local left used file
    left=$(names "$1")
    for file in "${@:2}"; do
        used=$(names "$file")
        printf '%6d %6d new  %s\n' "$(wc -l <<<"$used")" "$(comm -12 <(echo "$used") <(echo "$left") |
            wc -l)" "$(basename "$file")"
        left=$(comm -13 <(echo "$used") <(echo "$left"))
    done
    printf '%6d repositories in no manifest\n' "$(grep -c . <<<"$left")"
}
# [/snippet]

# paragraphs KIND GROUPS: read sorted lines "group<TAB>item", print one paragraph by group, in the
# order of the file GROUPS, then the groups without a sentence
paragraphs() {
    awk -F'\t' -v kind="$1" -v sentences="$2" '
        function show(g,   title) {
            title = g == "." ? "At the first level" : g == "other" ? "Other names" : "`" g "/`"
            printf "**%s: %d.**%s\n\n", title, count[g], sentence[g] == "" ? "" : " " sentence[g]
            print "```{=latex}\n\\nopagebreak\\begingroup\\sffamily\\scriptsize\\raggedright" \
                  "\\hyphenpenalty=10000\\exhyphenpenalty=10000\n```\n"
            print items[g] "\n\n```{=latex}\n\\par\\endgroup\\medskip\n```\n"
            delete count[g]
        }
        BEGIN { while ((getline line < sentences) > 0) {
                    split(line, f, "|")
                    if (f[1] == kind) { order[++n] = f[2]; sentence[f[2]] = f[3] } } }
        { if (!($1 in count)) seen[++m] = $1
          items[$1] = count[$1]++ ? items[$1] ", " $2 : $2 }
        END { for (i = 1; i <= n; i++) if (order[i] in count) show(order[i])
              for (i = 1; i <= m; i++) if (seen[i] in count) show(seen[i]) }'
}

# tree_groups MANIFEST GROUPS: the projects by top-level directory of the tree
tree_groups() {
    projects "$1" | sort | awk -v OFS='\t' '{
        slash = index($1, "/"); top = slash ? substr($1, 1, slash - 1) : "."
        shown = substr($1, slash + 1)
        if ($2 != $1 && $2 != "platform/" $1) shown = shown " (" $2 ")"
        print top, shown }' | sort -s -t$'\t' -k1,1 | paragraphs tree "$2"
}

# server_groups MANIFEST SERVER GROUPS: the other names, each one in the longest prefix that matches
server_groups() {
    only "$2" "$1" | awk -v OFS='\t' -v sentences="$3" '
        BEGIN { while ((getline line < sentences) > 0) {
                    split(line, f, "|"); if (f[1] == "server") known[f[2]] = 1 } }
        { group = $1
          while (group != "" && !(group in known)) if (!sub("/[^/]*$", "", group)) group = ""
          if (group == "") print "other", $1
          else print group, group == $1 ? $1 : substr($1, length(group) + 2) }' |
        paragraphs server "$3"
}

appendix() {
    local line projects total rest
    projects=$(projects "$1" | wc -l) total=$(names "$2" | wc -l) rest=$(only "$2" "$1" | wc -l)
    while IFS= read -r line; do
        case $line in
        @tree-groups@)   tree_groups "$1" "$4" ;;
        @server-groups@) server_groups "$1" "$2" "$4" ;;
        *) line=${line//@projects@/$projects} line=${line//@server@/$total}
           printf '%s\n' "${line//@rest@/$rest}" ;;
        esac
    done < "$3"
}

case ${1:-}:$# in
fetch:3|only:3|compare:3|appendix:5|groups:[23]) "$@" ;;
cover:*) [ $# -ge 3 ] || usage; "$@" ;;
*) usage ;;
esac
