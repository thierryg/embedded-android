#!/bin/bash
# kmi.sh - compare the symbols that kernel modules need with those that a kernel offers.
#
# Usage: kmi.sh [-v] MODULE.SYMVERS MODULE.ko...
#        -v   print every symbol, not only the problems
#
# The same program as kmi.py, with modprobe and modinfo (package kmod).
set -euo pipefail
export LC_ALL=C PATH=$PATH:/usr/sbin:/sbin
verbose=0
[ "${1:-}" = -v ] && { verbose=1; shift; }
[ $# -ge 2 ] || { sed -n '4,5p' "$0" | cut -c3-; exit 1; }
symvers=$1 bad=0
shift
for module; do
    path=$(realpath "$module")
    magic=$(modinfo -F vermagic "$path")
    # modprobe prints "0xCRC <tab> symbol"; awk joins it with the table of the kernel.
    modprobe --dump-modversions "$path" | sort -k2,2 |
        awk -F'\t' -v name="${module##*/}" -v magic="${magic% }" -v verbose=$verbose '
            function hex(text) { return sprintf("%8s", substr(tolower(text), 3)) }
            NR == FNR { crc[$2] = hex($1); from[$2] = $3; next }
            {
                mine = hex($1); state = !($2 in crc) ? "MISSING" : crc[$2] == mine ? "ok" : "CHANGED"
                count[state]++; gsub(/ /, "0", mine)
                if (verbose || state != "ok")
                    lines = lines sprintf("  %-8s%s  %s  %s\n", state, mine, $2, $2 in crc ? from[$2] : "-")
            }
            END {
                printf "%s: %d ok, %d CHANGED, %d MISSING  [%s]\n%s", name, count["ok"],
                    count["CHANGED"], count["MISSING"], magic, lines
                exit count["CHANGED"] + count["MISSING"] > 0
            }' "$symvers" - || bad=1
done
exit $bad
