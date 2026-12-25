#!/bin/bash
# check that every address of the links and of the bibliography answers
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB
{ cut -d'|' -f2 $S/parts/H.links.md | tr -d ' '; grep -oE 'url *= *[{"][^}"]*' $S/parts/H.bib | sed -E 's/^url *= *[{"]//; s/\\//g'; } | sort -u |
while read -r u; do c=$(curl -sSL -m 25 -A "Mozilla/5.0 (X11; Linux x86_64)" -o /dev/null -w "%{http_code}" "$u" 2>/dev/null); [ "$c" = 200 ] || echo "$c $u"; done
echo checked
