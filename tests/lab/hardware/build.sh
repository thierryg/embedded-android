#!/bin/bash
# build.sh CHAPTER...: draft build and page images
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; cd $REPO
export BOOK_BUILD=$S/build-F
python3 scripts/build_pdf.py -o $S/build-F/draft.pdf --draft "$@" 2>&1 | tail -15
grep -a "Overfull\|Missing character" $S/build-F/draft/draft.log | awk '{ if ($0 ~ /Missing/ || $0+0>=0) print }' | grep -aE 'Missing|\(([0-9]{2,})\.' | head
rm -f $S/tmpF/pg-*.png
pdftoppm -r 60 -png $S/build-F/draft.pdf $S/tmpF/pg
ls $S/tmpF/pg-*.png | wc -l
