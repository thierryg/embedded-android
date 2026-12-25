#!/bin/bash
# minisoong.sh - the stages of an incremental build of Android, in one page.
#
# Usage: minisoong.sh DIRECTORY [TARGET...]
#
# The same program as minisoong.py: it reads DIRECTORY/mini.bp and writes the same
# out/build.ninja and out/build.ninja.used, then calls ninja.
set -euo pipefail
shopt -s nullglob
export LC_ALL=C
[ $# -ge 1 ] || { echo "Usage: minisoong.sh DIRECTORY [TARGET...]" >&2; exit 1; }
self=$(cd "$(dirname "$0")" && pwd)
cd "$1"
shift

# value KIND NAME: the present value of an input of the analysis
value() {
    case $1 in
        file) sha256sum "$2" | cut -d' ' -f1 ;;
        env) echo "${!2:-}" ;;
        glob) local files=($2); echo "${files[*]}" ;;
    esac
}

# The list of the inputs grows in a file: read KIND NAME is called in subshells.
read_input() {
    local val
    val=$(value "$1" "$2")
    printf '%s %s\t%s\n' "$1" "$2" "$val" >> out/used.tmp
    echo "$val"
}

# reason: why must the analysis run? Nothing if its last result is still good.
reason() {
    [ -e out/build.ninja ] || { echo "there is no out/build.ninja"; return; }
    local key old
    while IFS=$'\t' read -r key old; do
        [ "$(value "${key%% *}" "${key#* }")" = "$old" ] || { echo "$key has changed"; return; }
    done < out/build.ninja.used
}

# strings TEXT: the content of the strings between quotes, one per line
strings_of() { grep -o '"[^"]*"' <<<"$1" | tr -d '"'; }

# module: write the steps of the module described by $type, $name, $srcs, $shared_libs
module() {
    [ -n "$type" ] || return 0
    local objects=() libs=() tocs=() pattern source lib
    while read -r pattern; do
        for source in $(read_input glob "$pattern"); do
            objects+=("out/obj/$name/${source%.c}.o")
            echo "build ${objects[-1]}: cc $source"
        done
    done <<<"$srcs"
    if [ "$type" = cc_library_shared ]; then
        echo "build out/$name.so: ld_shared ${objects[*]}"
        echo "  soname = $name.so"
        echo "build out/$name.so.toc: toc out/$name.so"
    else
        for lib in $shared_libs; do libs+=("out/$lib.so"); tocs+=("out/$lib.so.toc"); done
        echo "build out/$name: ld ${objects[*]} | ${tocs[*]} || ${libs[*]}"
        echo "  libs = ${libs[*]}"
    fi
}

# analyze: turn the modules of mini.bp into the steps of out/build.ninja
analyze() {
    local type="" name="" srcs="" shared_libs="" line
    echo "# written by minisoong, do not edit"
    echo "cflags = $(read_input env EXTRA_CFLAGS)"
    cat "$self/rules.ninja"
    read_input file mini.bp >/dev/null
    while IFS= read -r line; do
        case $line in
            [a-z]*" {") type=${line% *} srcs="" shared_libs="" ;;
            *" name: "*) name=$(strings_of "$line") ;;
            *" srcs: "*) srcs=$(strings_of "$line") ;;
            *" shared_libs: "*) shared_libs=$(strings_of "$line") ;;
            "}") module; type="" ;;
        esac
    done < mini.bp
}

why=$(reason)
echo "analysis: ${why:-nothing to do}"
if [ -n "$why" ]; then
    mkdir -p out
    rm -f out/used.tmp
    analyze > out/build.ninja
    mv out/used.tmp out/build.ninja.used
fi
export NINJA_STATUS="step: "
exec ${NINJA:-ninja} -f out/build.ninja "$@"
