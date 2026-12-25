#!/bin/bash
# flame.sh - draw a flame graph (SVG) from the samples of simpleperf.
#
# Usage: simpleperf report-sample --show-callchain -i perf.data | flame.sh [-w WIDTH] [TITLE] > flame.svg
#
# Same picture as flame.py: the stacks are folded and counted by awk, sorted, then drawn by awk.
export LC_ALL=C
[ "$1" = -h ] && { sed -n '2,6s/^# \{0,1\}//p' "$0"; exit; }

page=1000
[ "$1" = -w ] && { page=$2; shift 2; }

# Print one line "stack<TAB>samples" for each different stack, from main to the innermost function.
fold() {
    awk '
    function simple(s,    before, n, part) {
        gsub(/\[[^]]*\]/, "", s); gsub(/std::__ndk1::|std::__1::/, "std::", s)
        do { before = s; gsub(/<[^<>()]*>|\([^<>()]*\)/, "", s) } while (s != before)
        gsub(/^ +| +$/, "", s); n = split(s, part, " "); s = part[n]; gsub(/;/, ":", s)
        return s == "" ? "?" : s
    }
    function finish() { if (stack != "") count[stack]++; stack = "" }
    /^sample:/ { finish(); inside = 1; next }
    inside && /^ *symbol: / { s = $0; sub(/^ *symbol: /, "", s); stack = simple(s) ";" stack }
    END { finish(); for (s in count) print s "\t" count[s] }' | sort -t$'\t' -k1,1
}

fold | awk -F'\t' -v title="${1:-Flame graph}" -v W="$page" -v ROW=18 -v MARGIN=30 '
function escape(s) { gsub(/&/, "\\&amp;", s); gsub(/</, "\\&lt;", s); gsub(/>/, "\\&gt;", s); return s }
# Keep a finished rectangle: depth, name, first and last sample.
function box(d, name, from, to) { n++; D[n] = d; N[n] = name; F[n] = from; T[n] = to }
function add(stack, samples,    frames, f, common) {
    frames = split(stack, f, ";") - 1; if (frames < 0) frames = 0
    common = 0
    while (common < frames && common < open && f[common + 1] == name[common]) common++
    while (open > common) { open--; box(open, name[open], start[open], position) }
    for (; open < frames; open++) { name[open] = f[open + 1]; start[open] = position }
    position += samples
}
BEGIN { open = 0; position = 0 }
{ add($1, $2) }
END {
    add("", 0); total = position
    if (!total) { print "flame: no sample" > "/dev/stderr"; exit 1 }
    for (i = 1; i <= n; i++) if ((T[i] - F[i]) / total * W >= 1 && D[i] > deepest) deepest = D[i]
    height = (deepest + 1) * ROW + MARGIN
    split("#f4a261 #f6bd60 #f7a072 #eec170", color, " ")
    printf "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%d\" height=\"%d\" ", W, height
    print "font-family=\"monospace\" font-size=\"11\">"
    printf "<text x=\"4\" y=\"18\" font-size=\"13\">%s, %d samples</text>\n", escape(title), total
    for (i = 1; i <= n; i++) {
        width = (T[i] - F[i]) / total * W; x = F[i] / total * W; y = height - (D[i] + 1) * ROW
        if (width < 1) continue
        label = N[i]; size = int((width - 4) / 6.7) - 2; if (size < 0) size = 0
        if (!(length(label) * 6.7 < width - 4)) label = substr(label, 1, size) ".."
        if (width < 34) label = ""
        printf "<g><title>%s: %d samples, %.1f%%</title>", escape(N[i]), T[i] - F[i], 100 * (T[i] - F[i]) / total
        printf "<rect x=\"%.1f\" y=\"%d\" width=\"%.1f\" height=\"%d\" fill=\"%s\"/>", x, y, width, ROW - 1, color[length(N[i]) % 4 + 1]
        printf "<text x=\"%.1f\" y=\"%d\">%s</text></g>\n", x + 3, y + 12, escape(label)
    }
    print "</svg>"
}'
