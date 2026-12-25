#!/bin/bash
# tombstone.sh - the useful lines of a tombstone, with functions and line numbers.
#
# Usage: tombstone.sh [-n FRAMES] TOMBSTONE [DIRECTORY...]
#
# Same result as tombstone.py. The directories contain the unstripped files; LLVM_BIN gives the
# directory of llvm-symbolizer and llvm-readelf (default: from PATH).
export LC_ALL=C
bin=${LLVM_BIN:+$LLVM_BIN/} max=8
[ "$1" = -n ] && { max=$2; shift 2; }
[ -r "$1" ] || { sed -n '2,7s/^# \{0,1\}//p' "$0"; exit 1; }
tombstone=$1; shift

declare -A files        # build identifier -> file
while IFS= read -r path; do
    [ "$(head -c 4 "$path" | tail -c 3)" = ELF ] || continue
    id=$("${bin}llvm-readelf" -n "$path" | sed -n 's/.*Build ID: \([0-9a-f]*\).*/\1/p' | head -n 1)
    [ -n "$id" ] && [ -z "${files[$id]}" ] && files[$id]=$path
done < <([ $# -gt 0 ] && find "$@" -type f | sort)

frames=0
frame='^#([0-9]+) pc ([0-9a-f]+)  ([^ ]+)(.*)$'
while IFS= read -r line; do
    line=$(sed 's/^[[:space:]]*//; s/[[:space:]]*$//' <<< "$line")
    [[ $line =~ ^(Cmdline|Abort\ message|Cause|signal)[^A-Za-z_] ]] && echo "$line"
    if [[ $line =~ $frame ]]; then
        [ "$frames" -lt "$max" ] || continue
        number=${BASH_REMATCH[1]} address=${BASH_REMATCH[2]} path=${BASH_REMATCH[3]} rest=${BASH_REMATCH[4]}
        id=$(sed -n 's/.*(BuildId: \([0-9a-f]*\))$/\1/p' <<< "$rest")
        function=$(sed 's/ (BuildId: [0-9a-f]*)$//; s/^ (\(.*\))$/\1/' <<< "$rest")
        if [ -n "$id" ] && [ -n "${files[$id]}" ]; then
            "${bin}llvm-symbolizer" --obj "${files[$id]}" --functions=short --basenames "0x$address" |
                awk -v n="$number" 'NF { if (name == "") name = $0
                    else { sub(/:[0-9]+$/, ""); print "  #" n " " name " at " $0; name = "" } }'
        else
            echo "  #$number ${function:-?} (${path##*/})"
        fi
        frames=$((frames + 1))
    elif [ "$frames" -gt 0 ]; then
        break
    fi
done < <(grep -aE '^(Cmdline|Abort message|Cause|signal)|^ *#[0-9]+ pc |^$' "$tombstone")
