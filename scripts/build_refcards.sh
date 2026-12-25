#!/bin/bash
# build_refcards.sh - build_refcards.py in bash: convert the reference cards to PDF.
#
# Usage: build_refcards.sh [NAME...]     build these cards (adb, fastboot...), or all of them
#        build_refcards.sh --list        print the names and the titles
#
# Each card becomes refcards/NAME.pdf, A4 landscape, at most two pages. refcards/all-refcards.pdf
# contains all the cards. Pipeline: Markdown -> Pandoc + refcards/card.lua, card.tex -> LuaLaTeX;
# pdfunite (poppler-utils) joins the files. Intermediate files go to book/build/refcards, or to
# refcards/ in the directory BOOK_BUILD. A card that is too long, or has a line that is too wide,
# is an error.
set -uo pipefail
export LC_ALL=C.UTF-8
root=$(cd "$(dirname "$0")/.." && pwd)
cards=$root/refcards
build=$(realpath -m "${BOOK_BUILD:-$root/book/build}")/refcards
max_pages=2 max_overfull=1.0
# The same sources give the same PDF: no date and no identifier of the moment.
export SOURCE_DATE_EPOCH=1796083200 FORCE_SOURCE_DATE=1
fail() { echo "build_refcards.sh: $*" >&2; exit 1; }

# run COMMAND...: on failure, show the useful part of the output and stop.
run() {
    local output
    output=$("$@" 2>&1) && return
    echo "build_refcards.sh: $1 $(basename "$2") failed:" >&2
    if grep -qa '^!' <<<"$output"; then grep -am1 -A9 '^!' <<<"$output" >&2; else tail -20 <<<"$output" >&2; fi
    exit 1
}

# names: the cards, in the order of their numbers
names() { grep -H '^number:' "$cards"/*.md | sed -E 's|.*/([^/]+)\.md:number: *([0-9]+)|\2 \1|' | sort -n | cut -d' ' -f2; }

# card NAME: build one card. Two runs of LaTeX: the footer needs the number of pages.
card() {
    local name=$1 log pages wide missing
    [ -f "$cards/$name.md" ] || fail "there is no card $name; try --list"
    run pandoc "$cards/$name.md" --from markdown-smart --to latex --template "$cards/card.tex" \
        --lua-filter "$cards/card.lua" -o "$build/$name.tex"
    cd "$build" || exit 1
    run lualatex -interaction=nonstopmode -halt-on-error "$name.tex"
    run lualatex -interaction=nonstopmode -halt-on-error "$name.tex"
    log=$(tr '\n' ' ' <"$name.log")
    pages=$(sed -nE 's/.*Output written on [^(]*\(([0-9]+) +page.*/\1/p' <<<"$log")
    wide=$(grep -oE 'Overfull \\hbox \([0-9.]+pt' <<<"$log" | grep -oE '[0-9.]+' | sort -rn | head -1)
    missing=$(grep -oE 'Missing character: There is no .' <<<"$log" | sed 's/.* //' | sort -u | paste -sd' ')
    [ "$pages" -le $max_pages ] || fail "$name: $pages pages, the maximum is $max_pages"
    awk "BEGIN { exit !(${wide:-0} > $max_overfull) }" && fail "$name: a line is $wide pt too wide"
    [ -z "$missing" ] || fail "$name: characters without a glyph: $missing"
    cp "$name.pdf" "$cards/"
    echo "refcards/$name.pdf ($pages page$([ "$pages" = 1 ] || echo s))"
}

if [ "${1:-}" = --list ]; then
    for name in $(names); do
        printf '%-12s %s\n' "$name" "$(sed -nE 's/^title: *"?([^"]+)"?$/\1/p' "$cards/$name.md")"
    done
    exit
fi
case ${1:-} in -*) sed -n '4,5s/^# //p' "$0" >&2; exit 2 ;; esac
absent=
for tool in pandoc lualatex pdfunite; do command -v $tool >/dev/null || absent+=", $tool"; done
[ -z "$absent" ] || fail "missing: ${absent#, }; run \"make deps\""
mkdir -p "$build"
[ $# -gt 0 ] || set -- $(names)
# At most four cards at the same time; the messages are printed in order.
running=() status=0
for name; do
    while [ "$(jobs -rp | wc -l)" -ge 4 ]; do sleep 0.1; done
    (card "$name") >"$build/$name.message" 2>&1 &
    running+=($!)
done
for name; do
    wait "${running[0]}" || status=1
    running=("${running[@]:1}")
    cat "$build/$name.message"
done
[ $status = 0 ] || exit 1
parts=()
for name in $(names); do
    [ -f "$cards/$name.pdf" ] || exit 0
    parts+=("$cards/$name.pdf")
done
run pdfunite "${parts[@]}" "$cards/all-refcards.pdf"
echo "refcards/all-refcards.pdf (${#parts[@]} cards)"
