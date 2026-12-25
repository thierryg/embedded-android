#!/bin/bash
# modules.sh - the modules (APEX) that are active on the device, and what each of them brings.
#
# Usage: modules.sh [PATTERN]        PATTERN selects names, for example: modules.sh 'android.(art|wifi)$'
#
# Columns: name, version, partition of the file, size in KB, file system, factory or updated,
# jars in the boot class path (B) and in system_server (S), services of init (I),
# shared libraries of 64 bits (L), APKs (A).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../lib.sh"
need_device

# [snippet:modules]
# One pass on the device; each line begins with a letter that says what it describes. apexd
# writes the list of the modules to one XML file; the rest is visible under /apex.
sh_root '
env=$(tr "\0" "\n" < /proc/$(pidof system_server)/environ)
echo "$env" | sed -n "s/^BOOTCLASSPATH=//p" | tr ":" "\n" | sed "s/^/B /"
echo "$env" | sed -n "s/^SYSTEMSERVERCLASSPATH=//p" | tr ":" "\n" | sed "s/^/S /"
grep -h " /apex/[^@ ]* " /proc/mounts | sed "s/^[^ ]*/F/"
grep -r "^service " /apex/*/etc --include="*.rc" | sed "s/^/I /"
find /apex/*/lib64 /apex/*/app /apex/*/priv-app -name "*.so" -o -name "*.apk" 2>/dev/null | sed "s/^/L /"
stat -c "Z %n %s" /*/apex/*.apex /data/apex/active/*.apex 2>/dev/null
tr ">" "\n" < /apex/apex-info-list.xml | sed -n "s/<apex-info /X /p"' 2>/dev/null | awk -v pattern="${1:-.}" '
# value NAME: an attribute of the XML line; module PATH: the third part of /apex/NAME/...
function value(name) { return match($0, " " name "=\"[^\"]*") ? substr($0, RSTART + length(name) + 3, RLENGTH - length(name) - 3) : "" }
function module(path, part) { split(path, part, "/"); sub(/@.*/, "", part[3]); return part[3] }
$1 == "B" { boot[module($2)]++ }
$1 == "S" { server[module($2)]++ }
$1 == "I" && $2 !~ /^\/apex\/[^\/]*@/ { service[module($2)]++ }
$1 == "L" && $2 !~ /^\/apex\/[^\/]*@/ { if ($2 ~ /apk$/) apk[module($2)]++; else lib[module($2)]++ }
$1 == "F" { type[module($2)] = $3 }
$1 == "Z" { size[$2] = $3 }
$1 == "X" && value("isActive") == "true" && value("moduleName") ~ pattern {
    m = value("moduleName"); kb = size[value("modulePath")] / 1024
    row[m] = sprintf("%-9s %-10s %6d %-5s %-7s B=%d S=%d I=%d L=%d A=%d", value("versionCode"),
        tolower(value("partition")), kb, type[m], value("isFactory") == "true" ? "factory" : "updated",
        boot[m], server[m], service[m], lib[m], apk[m])
    if (length(m) > width) width = length(m)
    total += kb; n++; if (value("partition") == "SYSTEM") generic++
}
END {
    for (m in row) printf "%-*s %s\n", width, m, row[m] | "sort"
    close("sort")
    printf "%d modules, %d MB, %d of them in system\n", n, total / 1024, generic
}'
# [/snippet]
