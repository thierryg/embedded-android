#!/bin/bash
# fetch.sh - fetch the small run-time libraries of the example (65 MB) into $AA_WORK/tools/lang.
#
# Usage: fetch.sh            download what is missing; a failure only removes one language
#        fetch.sh --check    say what is present
#
# Every file has a fixed version and a SHA-256, checked before it is unpacked:
#   lua/       sources of the interpreter          quickjs/   sources of the engine, one file
#   python-ABI/  official build of CPython         clojure/   compiler and library, with spec/
#   nim/       compiler of Nim for this machine               and core-specs/, which it needs
#   fpc-rtl/   sources of the run time of Pascal
# The compilers of Rust, Go, and Free Pascal come from the packages of the Linux distribution
# (rustc, golang-go, fp-compiler); $AA_WORK/tools/go is preferred when it exists.
set -uo pipefail
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../env.sh"
d=$AA_WORK/tools/lang
ABI=${ABI:-x86_64}
names=(lua quickjs "python-$ABI" clojure spec core-specs nim fpc-rtl)
if [ "${1:-}" = --check ]; then
    for n in "${names[@]}"; do [ -d "$d/$n" ] && echo "present  $n" || echo "MISSING  $n"; done
    exit
fi
mkdir -p "$d"

# get NAME FILE SHA256 URL COMMAND...: download FILE, check it, unpack it into the directory NAME
# with COMMAND, which runs in this directory and finds the file at $f
get() {
    local name=$1 f=$d/$2 sum=$3 url=$4
    shift 4
    [ -d "$d/$name" ] && return
    curl -fsSL --retry 2 -o "$f" "$url" || { echo "fetch.sh: no $name: download failed" >&2; return 1; }
    echo "$sum  $f" | sha256sum --check --quiet || { echo "fetch.sh: no $name: bad checksum" >&2; rm "$f"; return 1; }
    mkdir -p "$d/$name.part"
    (cd "$d/$name.part" && "$@" "$f") && mv "$d/$name.part" "$d/$name" || echo "fetch.sh: no $name: cannot unpack" >&2
    rm -f "$f"
}
untar() { tar --strip-components=1 -xf "$1"; }
unzip_q() { unzip -q "$1"; }
nim_part() { tar --strip-components=1 -xf "$1" nim-2.4.4/bin/nim nim-2.4.4/lib nim-2.4.4/config; }
python_part() { tar --exclude=test --exclude=testbed -xf "$1"; }
jar() { cp "$1" .; }

get lua lua.tar.gz 1c4b4068d67061f2a2231ad2b5422e77acea1487ea9890f6320af614f4373dce \
    https://www.lua.org/ftp/lua-5.5.1.tar.gz untar
get quickjs quickjs.zip 755a7a2f1c432402e31d7b7e903be09ce30d73a3be6ed4c9f219e1c0621946c7 \
    https://github.com/quickjs-ng/quickjs/releases/download/v0.19.0/quickjs-amalgam.zip unzip_q
if [ "$ABI" = aarch64 ]; then
    py=d15c5fd798d5e159754a75ac7a20af3915a6204f2afa49fbc82b49eb367dbdeb
else
    py=afa3a725a5ac5855b266d2da4e81b83971dcd85a064c42c5409943c2827d3350
fi
get "python-$ABI" python.tar.gz $py \
    "https://www.python.org/ftp/python/3.15.3/python-3.15.3-$ABI-linux-android.tar.gz" python_part
get nim nim.tar.xz 8b6b8f7c633d2dd90051dbf22ab3b7cbac24a59d33dcf9a6426dceac2ac4ecd2 \
    https://nim-lang.org/download/nim-2.4.4-linux_x64.tar.xz nim_part
get fpc-rtl fpc-rtl.tar.gz 6b8ce22fe0a27299d4d5175b772aaecf7664a387ff93659e45650bd1d5577d03 \
    'https://gitlab.com/freepascal.org/fpc/source/-/archive/release_3_2_2/source-release_3_2_2.tar.gz?path=rtl' untar
maven=https://repo1.maven.org/maven2/org/clojure
get clojure clojure.jar 7fbd2337e34ac57cb501d1b2238ca2544535e2cd62de271d3800f8d2afcfffb7 \
    $maven/clojure/1.12.8/clojure-1.12.8.jar jar
get spec spec.jar 94cd99b6ea639641f37af4860a643b6ed399ee5a8be5d717cff0b663c8d75077 \
    $maven/spec.alpha/0.5.238/spec.alpha-0.5.238.jar jar
get core-specs core-specs.jar eb73ac08cf49ba840c88ba67beef11336ca554333d9408808d78946e0feb9ddb \
    $maven/core.specs.alpha/0.4.74/core.specs.alpha-0.4.74.jar jar
exit 0
