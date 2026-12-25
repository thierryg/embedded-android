#!/bin/bash
# schema2json.sh FILE... - turn "name value" lines into a JSON object: the bash version of schema2json.py.
#
# To use it in the genrule, declare it with sh_binary_host instead of python_binary_host.
set -eu
grep -hvE '^(#|[[:space:]]*$)' "$@" | LC_ALL=C sort -k1,1 | awk '
    { line[NR] = sprintf("    \"%s\": %d", $1, $2) }
    END { print "{"; for (i = 1; i <= NR; i++) print line[i] (i < NR ? "," : ""); print "}" }'
