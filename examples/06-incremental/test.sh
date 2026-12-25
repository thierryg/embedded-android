#!/bin/bash
# test.sh - change one thing at a time in a copy of tree/, and look at the steps that run
cd "$(dirname "$0")" || exit 1
. ../lib.sh
for tool in ninja gcc readelf; do
    command -v $tool >/dev/null || { echo "06-incremental: SKIP, $tool is missing"; exit 0; }
done
W=$(mktemp -d)
trap 'rm -r "$W"' EXIT
unset EXTRA_CFLAGS

# build VERSION: run one version, and give the stages and the steps on one line
build() {
    "./minisoong.$1" "$W/$1" 2>&1 | sed -E 's/^step: //; s/^ninja: no work to do\.$/no step/' |
        sed -E 's/^analysis: nothing to do/ANALYSIS no/; s/^analysis: .*/ANALYSIS yes/' |
        LC_ALL=C sort | paste -sd' ' | sed 's/^/ /; s/out.obj.[a-z]*.//g; s/out.//g'
}
# change TEXT COMMAND PATTERN: change both copies of the tree, build them, compare the steps
change() {
    local version result
    for version in py sh; do
        (cd "$W/$version" && eval "$2")
        result=$(build $version)
        expect "$version: $1" "$3" "$result"
        [ "$version" = sh ] || echo "          $result"
    done
}
cp -r tree "$W/py"
cp -r tree "$W/sh"
change "first build: everything" true \
    '^ ANALYSIS yes CC app/main.o CC lib/greet.o LD greet LD libgreet.so TOC libgreet.so.toc$'
expect "the two versions write the same graph" '^$' "$(diff "$W/py/out/build.ninja" "$W/sh/out/build.ninja")"
expect "the two versions note the same inputs" '^$' \
    "$(diff "$W/py/out/build.ninja.used" "$W/sh/out/build.ninja.used")"
expect "the program runs" '^Hello, Android$' "$("$W/py/out/greet")"
change "no change: no step" true '^ ANALYSIS no no step$'
change "body of a library function: the program is not linked again" \
    'sed -i s/Hello,/Good-morning,/ lib/greet.c' '^ ANALYSIS no CC lib/greet.o LD libgreet.so TOC libgreet.so.toc$'
expect "the program uses the new library" '^Good-morning, Bob$' "$("$W/sh/out/greet" Bob)"
change "new exported function: the program is linked again" \
    'echo "int greet_count(void) { return 1; }" >> lib/greet.c' \
    '^ ANALYSIS no CC lib/greet.o LD greet LD libgreet.so TOC libgreet.so.toc$'
change "header: all that includes it" 'echo "/* comment */" >> include/greet.h' \
    '^ ANALYSIS no CC app/main.o CC lib/greet.o LD greet LD libgreet.so TOC libgreet.so.toc$'
change "new file that a glob matches: analysis" 'echo "int more = 1;" > lib/more.c' \
    '^ ANALYSIS yes CC lib/more.o LD greet LD libgreet.so TOC libgreet.so.toc$'
change "comment in the blueprint file: analysis, then no step" 'echo "// comment" >> mini.bp' \
    '^ ANALYSIS yes no step$'
export EXTRA_CFLAGS=-Os
change "variable that the analysis reads: analysis, all is compiled again" true \
    '^ ANALYSIS yes CC app/main.o CC lib/greet.o CC lib/more.o LD greet LD libgreet.so TOC libgreet.so.toc$'
export OTHER_VARIABLE=1
change "variable that the analysis does not read: nothing" true '^ ANALYSIS no no step$'
finish
