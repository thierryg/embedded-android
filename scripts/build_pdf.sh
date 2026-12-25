#!/bin/bash
# build_pdf.sh - build_pdf.py in bash: convert the Markdown sources of the book to PDF.
#
# Usage: build_pdf.sh [-o output.pdf]          the whole book
#        build_pdf.sh --draft chapter.md...    a quick build of some chapters
#                                              (result: book/build/draft.pdf)
#        build_pdf.sh --toc                    only update the plan in README.md
#
# Pipeline: Markdown -> Pandoc + filter.lua -> LaTeX -> LuaLaTeX, BibTeX, MakeIndex.
# Diagrams in book/figures are rendered by Graphviz (*.dot) and gnuplot (*.gp).
# Intermediate files go to book/build, or to the directory of the variable BOOK_BUILD.
set -uo pipefail
export LC_ALL=C.UTF-8
shopt -s nullglob
root=$(cd "$(dirname "$0")/.." && pwd)
book=$root/book readme=$root/README.md
build=$(realpath -m "${BOOK_BUILD:-$book/build}")
fail() { echo "build_pdf.sh: $*" >&2; exit 1; }

# run LOG COMMAND...: on failure, show the useful part of the output and stop.
run() {
    local log=$1
    shift
    "$@" >"$log" 2>&1 && return
    echo "build_pdf.sh: $1 failed:" >&2
    if grep -qa '^!' "$log"; then grep -am1 -A9 '^!' "$log" >&2; else tail -30 "$log" >&2; fi
    exit 1
}

# render_figures DIRECTORY: every figure whose source is newer than its PDF, in parallel.
render_figures() {
    local source pdf jobs=()
    mkdir -p "$1"
    for source in "$book"/figures/*.dot "$book"/figures/*.gp; do
        pdf=$1/$(basename "${source%.*}").pdf
        [ "$pdf" -nt "$source" ] && continue
        while [ "$(jobs -rp | wc -l)" -ge "$(nproc)" ]; do wait -n; done
        case $source in
        *.dot) run "$pdf.log" dot -Tpdf "$source" -o "$pdf" & ;;
        *.gp)  run "$pdf.log" gnuplot -c "$source" "$pdf" & ;;
        esac
        jobs+=($!)
    done
    for source in "$book"/figures/*.png; do cp -p "$source" "$1"; done       # screenshots
    for source in "${jobs[@]}"; do wait "$source" 2>/dev/null; [ $? -ne 1 ] || exit 1; done
}

# report_problems LOG: what LaTeX does not treat as an error.
report_problems() {
    tr '\n' ' ' <"$1" | grep -aoE "(Citation|Reference) \`[^']*' .{0,20}undefined|Label \`[^']*' multiply defined|Missing character: There is no .{1,3} " |
        sort | uniq -c | sort -rn | head -30 | sed -E 's/^ *([0-9]+) (.*[^ ]) *$/warning: \2 (\1)/' >&2
}

# build NAME OUTPUT CHAPTER...: LaTeX runs several times, the index and the references need it.
build() {
    local name=$1 output=$2 directory=$build/$1 pages
    shift 2
    render_figures "$directory/figures"
    cp "$book/references.bib" "$book/index.ist" "$directory"
    cd "$book" || exit 1
    BOOK_EXAMPLES=$root/examples run "$directory/pandoc.out" pandoc metadata.yaml "$@" \
        --from markdown+smart+raw_tex --to latex --standalone --toc --top-level-division=chapter --natbib \
        --lua-filter filter.lua --include-in-header preamble.tex --highlight-style tango -o "$directory/$name.tex"
    cd "$directory" || exit 1
    latex() { run "$name.out" lualatex -interaction=nonstopmode -halt-on-error "$name.tex"; }
    latex
    if [ "$name" = book ]; then
        # plainnat gives a letter to the references of one author and year, and stops after 30 of them. The
        # citations of this book are numbers: always use the same letter, and remove it from the result.
        sed 's/last\.extra\.num int\.to\.chr\$/"b"/' "$(cd "$book" && kpsewhich plainnat.bst)" > plainnat.bst
        run bibtex.out bibtex "$name"
        grep '^Warning' bibtex.out >&2
        sed -i 's/{\\natexlab{.}}//g' "$name.bbl"
        latex
        run makeindex.out makeindex -q -s index.ist "$name"
        latex
        latex
        report_problems "$name.log"
    fi
    cp "$name.pdf" "$output"
    pages=$(tr '\n' ' ' <"$name.out" | sed -nE 's/.*Output written on [^(]*\(([0-9]+) +pages.*/\1/p')
    echo "Built $output (${pages:-?} pages, $(awk -v s="$(stat -c %s "$output")" 'BEGIN { printf "%.1f", s / 1e6 }') MB)"
}

# table_of_contents: the plan of the book, from the headings of the chapters.
table_of_contents() {
    awk '
        BEGIN { split("A B C D E F G H I J K L", letters, " ") }
        # The marks of a file (part, appendix) come before its headings.
        FNR == 1 { code = 0; file = FILENAME; sub(/.*\//, "", file)
            while ((getline line < FILENAME) > 0) {
                if (match(line, /\\part\{[^}]+\}/)) out("\n### " substr(line, RSTART + 6, RLENGTH - 7) "\n")
                if (index(line, "\\appendix")) { appendix = 1; mark = 1 } }
            close(FILENAME)
            if (mark) { out("\n### Appendices\n"); mark = 0 } }
        /^```/ { code = !code }
        !code && /^##? ./ {
            level = /^## / ? 2 : 1; title = $0; sub(/^##? /, "", title); sub(/[ \t]*\{[^}]*\}[ \t]*$/, "", title)
            plain = title == "Preface" || title == "Glossary"
            if (level == 2) { if (!plain && !appendix) out("  - " title) }
            else {
                link = "[" title "](book/chapters/" file ")"
                if (plain) out("- " link)
                else if (appendix) out("- **" letters[++letter] ".** " link)
                else out("- **" ++number ".** " link) } }
        function out(text) { all = all text "\n" }
        END { sub(/^\n+/, "", all); printf "%s- Bibliography and index (in the PDF)\n", all }' "$book"/chapters/*.md
}

# update_chapter_numbers: correct the numbers in links such as [chapter 12](#sec-x) or [appendix B](#app-z).
# The files are ordered by name, so adding one changes the following numbers.
update_chapter_numbers() {
    local numbers file new
    numbers=$(mktemp) new=$(mktemp)
    awk '/^\\appendix/ { number = 0; appendix = 1 }
         /^```/ { code = !code; next }
         !code && /^##?#?#? ./ {
             if (/^# / && !index($0, "{-")) number++
             while (match($0, /\{#[A-Za-z0-9_-]+/)) { print substr($0, RSTART + 2, RLENGTH - 2), appendix ? substr("ABCDEFGHIJKLMNOPQRSTUVWXYZ", number, 1) : number + 0; $0 = substr($0, RSTART + RLENGTH) } }' \
        "$book"/chapters/*.md >"$numbers"
    for file in "$book"/chapters/*.md; do
        awk 'NR == FNR { where[$1] = $2; next }
             { out = ""
               while (match($0, /\[(([Cc]hapter )?[0-9]+[a-z]?|[Aa]ppendix [A-Z])\]\(#(ch|sec|app)-[A-Za-z0-9_-]+\)/)) {
                   link = substr($0, RSTART, RLENGTH); out = out substr($0, 1, RSTART - 1); $0 = substr($0, RSTART + RLENGTH)
                   name = link; sub(/.*#/, "", name); sub(/\)$/, "", name)
                   if (name in where) sub(/([0-9]+[a-z]?|[A-Z])\]/, where[name] "]", link)
                   out = out link }
               print out $0 }' "$numbers" "$file" >"$new"
        if ! cmp -s "$new" "$file"; then cat "$new" >"$file"; echo "$(basename "$file"): chapter numbers updated"; fi
    done
    rm -f "$numbers" "$new"
}

# update_readme: replace the plan between the two markers of README.md.
update_readme() {
    local toc new
    toc=$(mktemp) new=$(mktemp)
    { echo; table_of_contents; echo; } >"$toc"
    awk -v toc="$toc" '/<!-- toc:begin -->/ { print; while ((getline line < toc) > 0) print line; skip = 1 }
                       /<!-- toc:end -->/ { skip = 0 }  !skip { print }' "$readme" | awk 'NR > 1 && $0 == last && /toc:begin/ { next } { print; last = $0 }' >"$new"
    if ! cmp -s "$new" "$readme"; then cat "$new" >"$readme"; echo 'README.md: table of contents updated'; fi
    rm -f "$toc" "$new"
}

output=$root/embedded-android.pdf draft=() mode=book
while [ $# -gt 0 ]; do
    case $1 in
    -o | --output) output=$(realpath -m "${2:?}"); shift ;;
    --toc) mode=toc ;;
    --draft) mode=draft; shift; for file; do draft+=("$(realpath "$file")"); done; break ;;
    *) sed -n '4,7s/^# //p' "$0" >&2; exit 1 ;;
    esac
    shift
done
if [ $mode = toc ]; then update_chapter_numbers; update_readme; exit; fi
missing=()
for tool in pandoc lualatex bibtex makeindex dot gnuplot; do command -v $tool >/dev/null || missing+=($tool); done
[ ${#missing[@]} -eq 0 ] || fail "missing tools: ${missing[*]} (run 'make deps')"
if [ $mode = draft ]; then
    [ ${#draft[@]} -gt 0 ] || fail 'no chapter'
    build draft "$build/draft.pdf" "${draft[@]}"
else
    update_chapter_numbers
    build book "$output" "$book"/chapters/*.md
    update_readme
fi
