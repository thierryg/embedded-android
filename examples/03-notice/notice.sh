#!/bin/bash
# notice.sh - which licenses are cited for the files of a partition of Android (see notice.py).
#
# Usage: notice.sh FILE...              FILE is a NOTICE.xml.gz of the device; count the files
#        notice.sh -l LICENSE FILE...   list the files that cite this license, and why
set -euo pipefail
export LC_ALL=C
wanted=
[ "${1:-}" = -l ] && { wanted=$2; shift 2; }
[ -n "$wanted" ] ||
    printf '%10s %10s %10s %10s %10s %10s %10s %10s %10s %10s %10s\n' partition files Apache-2.0 BSD \
        ISC-0BSD MIT MPL GPL-2.0 GPL-3.0 LGPL other

for file; do
    # Every text is put on one line, then awk joins the names and the texts on contentId.
    zcat "$file" | tr '\n\t\r' '   ' | sed 's/&#x[0-9A-F]*;/ /g; s/  */ /g; s/<file-/\n<file-/g' |
    awk -v wanted="$wanted" '
    # cites(name, pattern): remember that the text "id" contains the sentence of a license.
    function cites(name, pattern) { if ($0 ~ pattern) licenses[id] = licenses[id] " " name }
    /^<file-name / {
        split($0, q, "\""); rest = $0; sub(/^[^>]*>/, "", rest); sub(/<\/file-name>.*/, "", rest)
        if (!(rest in seen)) { seen[rest]; order[++files] = rest }
        pair[++pairs] = q[2]; component[pairs] = q[4]; owner[pairs] = rest
    }
    /^<file-content / {
        split($0, q, "\""); id = q[2]
        cites("Apache-2.0", "Apache License,? Version 2\\.0")
        cites("BSD", "Redistribution and use in source and binary forms")
        cites("ISC-0BSD", "Permission to use, copy, modify, and(/or)? distribute this software")
        cites("MIT", "Permission is hereby granted, free of charge")
        cites("MPL", "Mozilla Public License")
        cites("GPL-2.0", "GNU GENERAL PUBLIC LICENSE Version 2,")
        cites("GPL-3.0", "GNU GENERAL PUBLIC LICENSE Version 3,")
        cites("LGPL", "GNU (LESSER|LIBRARY) GENERAL PUBLIC LICENSE Version")
    }
    END {
        for (i = 1; i <= pairs; i++) {
            n = split(licenses[pair[i]], names, " ")
            for (k = 1; k <= n; k++) {
                key = owner[i] SUBSEP names[k]
                if (!(key in found)) { found[key]; count[names[k]]++; any[owner[i]] }
                if (names[k] == wanted) print owner[i] "\t" component[i]
            }
        }
        if (wanted != "") exit
        for (i = 1; i <= files; i++) if (!(order[i] in any)) other++
        split(order[1], p, "/")
        printf "%10s %10d", p[2], files
        n = split("Apache-2.0 BSD ISC-0BSD MIT MPL GPL-2.0 GPL-3.0 LGPL", names, " ")
        for (k = 1; k <= n; k++) printf " %10d", count[names[k]]
        printf " %10d\n", other
    }' |
    if [ -z "$wanted" ]; then cat; else     # one line per file, with its components
        sort -u | awk -F'\t' '$1 != last { if (last != "") print line; line = $1 " " $2; last = $1; next }
                              { line = line ", " $2 } END { if (last != "") print line }'
    fi
done
