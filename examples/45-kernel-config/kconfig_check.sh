#!/bin/bash
# kconfig_check.sh - compare the configuration of a kernel with the requirements of Android.
#
# Usage: kconfig_check.sh CONFIG BASE.config [CONDITIONAL.xml]
#
# The same program as kconfig_check.py, with awk. It relies on the layout of the XML files of
# kernel/configs: one element per line.
set -euo pipefail
[ $# = 2 ] || [ $# = 3 ] || { sed -n '4p' "$0" | cut -c3-; exit 1; }
zcat -f "$1" | awk '
    # Remember one requirement, in the order of the files.
    function require(option, value) { wanted[++n] = option; want[n] = value }
    function element(line) { gsub(/<[^>]*>|[ \t]/, "", line); return line }

    /^CONFIG_/           { at = index($0, "="); name = substr($0, 1, at - 1); value = substr($0, at + 1) }
    /^# CONFIG_.* is not set/ { name = $2; value = "n" }
    FILENAME == "-"      { if (name != "") config[name] = value; name = ""; next }
    FILENAME == ARGV[2]  { if (name != "") require(name, value); name = ""; next }

    # The XML file: a group applies if none of its conditions is false. Skip the comments.
    /<!--/          { comment = 1 }
    /-->/           { comment = 0; next }
    comment         { next }
    /<group>/       { applies = 1; inside = 0 }
    /<conditions>/  { inside = 1 }
    /<\/conditions>/ { inside = 0 }
    /<key>/         { key = element($0) }
    /<value/        {
        value = element($0)
        if (inside) { if ((key in config ? config[key] : "n") != value) applies = 0 }
        else if (applies) require(key, value)
    }
    END {
        for (i = 1; i <= n; i++) {
            found = (wanted[i] in config) ? config[wanted[i]] : "(unknown option)"
            if (found == want[i] || (want[i] == "n" && !(wanted[i] in config))) continue
            failed++
            printf "%s: required %s, found %s\n", wanted[i], want[i], found
        }
        printf "%d requirements, %d not satisfied\n", n, failed
        exit failed > 0
    }' - "$2" ${3:+"$3"}
