#!/bin/bash
# make-release.sh - make-release.py in bash: describe an OTA package for the updater.
#
# Usage: make-release.sh PACKAGE URL [NAME=VALUE...]
set -euo pipefail
[ $# -ge 2 ] || { sed -n '4s/^# //p' "$0" >&2; exit 1; }
package=$1 url=$2
shift 2
metadata=$(unzip -p "$package" META-INF/com/android/metadata)
# field NAME: a line of the metadata, without the spaces that fill it
field() { sed -n "s/^$1=//p" <<<"$metadata" | sed 's/ *$//'; }
# quote TEXT: a JSON string
quote() { local t=${1//\\/\\\\}; t=${t//\"/\\\"}; printf '"%s"' "${t//$'\n'/\\n}"; }

IFS=: read -r _ offset size < <(field ota-streaming-property-files | tr ',' '\n' | grep '^payload.bin:')
version=$(field post-build | cut -d: -f2 | cut -d/ -f1)
declare -A fields=([device]=$(quote "$(field pre-device)") [version]=$(quote "$version")
    [build]=$(quote "$(field post-build-incremental)") [timestamp]=$(field post-timestamp)
    [securityPatch]=$(quote "$(field post-security-patch-level)") [notes]='""' [url]=$(quote "$url")
    [offset]=$offset [size]=$size)
for change; do
    name=${change%%=*} value=${change#*=}
    case $name in
    timestamp | offset | size) fields[$name]=$value ;;
    *) [ -n "${fields[$name]:-}" ] || { echo "unknown field: $name" >&2; exit 1; }
       fields[$name]=$(quote "$value") ;;
    esac
done
echo '{'
for name in device version build timestamp securityPatch notes url offset size; do
    echo "  \"$name\": ${fields[$name]},"
done
echo '  "headers": ['
unzip -p "$package" payload_properties.txt | sed '$!s/.*/    "&",/; $s/.*/    "&"/'
printf '  ]\n}\n'
