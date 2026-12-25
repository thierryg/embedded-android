#!/bin/bash
# check_links.sh - ask the server of each address of the appendix "Useful Links" and of the bibliography
# whether the page still exists.
#
# Usage: check_links.sh [-v]        -v also prints the addresses that work
#
# Only the start of each page is requested, 10 at a time. The exit status is 1 if an address does not work.
# Some sites refuse programs and answer 403, 404 or 429 while the page exists: open those in a browser.
root=$(cd "$(dirname "$0")/.." && pwd)

# check ADDRESS: print the HTTP status and the address; 000 means no answer. Two attempts.
check() {
    local status pause
    for pause in 6 0; do
        status=$(curl -sL -o /dev/null -r 0-2000 --connect-timeout 12 -m 40 -A 'Mozilla/5.0 (X11; Linux) check_links' \
            -w '%{http_code}' "$1")
        [ "$status" = 000 ] || [ "$status" = 429 ] || break
        sleep $pause
    done
    echo "$status $1"
}
export -f check

{ grep -ohE '\]\(https?://[^)]+\)' "$root/book/chapters/93-links-solutions.md" | sed 's/^](//; s/)$//'
  grep -oE 'url *= *\{https?://[^}]+' "$root/book/references.bib" | sed 's/.*{//'
} | sort -u | shuf | xargs -P 10 -d '\n' -I{} bash -c 'check "$1"' _ {} | sort |
awk -v verbose="${1:-}" '
    $1 ~ /^2/ { good++; if (verbose == "-v") print; next }
    { bad++; print }
    END { printf "%d addresses answer, %d do not\n", good, bad; exit bad > 0 }'
