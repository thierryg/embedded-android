#!/bin/bash
# draft.sh - build the draft of my nine chapters and list its problems
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
P=$REPO; S=$LAB; export AA_WORK=$S/w; cd $P/book/chapters || exit 1
f=(); for c in 45-kernel 45b-android-kernel 46-linux-basics 47-flash 48-porting 49-debugging 50-tracing 51-performance 52-testing; do f+=(book/chapters/$c.md); done
cd $P; BOOK_BUILD=$S/build-H timeout 580 python3 scripts/build_pdf.py --draft "${f[@]}" 2>&1 | tail -4
L=$S/build-H/draft/draft.log; grep -a "^Overfull" $L | awk '{gsub(/\(|pt/,"",$3)} $3+0>3' | cut -c1-120; grep -ac "Missing character" $L
sed 's/.*numberline//' $S/build-H/draft/draft.toc | grep 'chapter\.' | cut -c1-90
