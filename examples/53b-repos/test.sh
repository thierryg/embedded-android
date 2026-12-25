#!/bin/bash
# test.sh - run both versions on the sample, then on the server if the network is there.
cd "$(dirname "$0")" && . ../lib.sh
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT
platform=sample/platform.xml kernel=sample/kernel.xml server=sample/server.txt

# both ARGS...: run the two versions, check that they print the same text, keep it in $out
both() {
    out=$(python3 repos.py "$@" 2>&1)
    if [ "$out" = "$(./repos.sh "$@" 2>&1)" ]; then ok "same output: $*"
    else ko "the two versions differ: $*"; fi
}

both groups $platform
expect "it counts the projects" "^ +56 repositories" "$out"
both groups $server 1
both only $kernel $platform
expect "the kernel source is not in the platform manifest" "^kernel/build$" "$out"
if grep -q "^kernel/tests$" <<<"$out"; then ko "a project in a comment was read"
else ok "a project in a comment is ignored"; fi
both compare $kernel $server
expect "every project of the kernel is on the server" "^ +0 only in kernel.xml" "$out"
both cover $server $platform $kernel
echo "$out"
expect "some repositories are in no manifest" "[1-9][0-9]* repositories in no manifest" "$out"

both appendix $platform $server template.md groups.txt
expect "the total is in the text" "The server has 113 public repositories" "$out"
expect "a name that breaks the rule is printed" "make \(platform/build\)" "$out"
# every name of the server is in the appendix: count the items of the lists
items=$(grep -oE '^\*\*.*: [0-9]+\.\*\*' <<<"$out" | grep -oE '[0-9]+\.\*\*$' |
    awk '{ sum += $1 } END { print sum }')
expect "the groups contain all the repositories" "^113$" "$items"

for version in repos.py repos.sh; do
    expect "$version prints its usage for a wrong command" "Usage: $version" "$(./$version x 2>&1)"
done

if curl -fsS -m 20 -o /dev/null https://android.googlesource.com/platform/manifest 2>/dev/null; then
    python3 repos.py fetch server "$tmp/server.txt"
    ./repos.sh fetch platform/manifest:android-latest-release "$tmp/latest.xml"
    both compare "$tmp/latest.xml" "$tmp/server.txt"
    expect "every project of the manifest is public" "^ +0 only in latest.xml" "$out"
else
    echo "android.googlesource.com does not answer: download skipped"
fi
finish
