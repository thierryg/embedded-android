#!/bin/bash
# bootanim.sh - pack or check a boot animation: the same tool as bootanim.py, with zip and unzip.
#
#   bootanim.sh pack DIRECTORY FILE.zip   directory with desc.txt and the parts, to an archive
#   bootanim.sh check FILE.zip            find what /system/bin/bootanimation would refuse
export LC_ALL=C

# Writes the archive: desc.txt first, then the files of each part, sorted, not compressed.
pack() {
    local output=$(realpath -m "$2") new
    new=$(mktemp -u).zip # zip adds to an existing archive: start from a new one
    cd "$1" || return 1
    { echo desc.txt; find . -mindepth 2 -maxdepth 2 -type f | sed 's|^\./||' | sort; } >"$new.list"
    zip -q -0 -X "$new" -@ <"$new.list" || return 1
    echo "$(wc -l <"$new.list") files packed"
    unlink "$new.list"
    mv "$new" "$output"
}

# Width and height of the PNG image on the standard input; nothing for another format.
png_size() {
    od -An -v -tu1 -N24 | tr -s ' \n' ' ' | awk '
        $1 == 137 && $2 == 80 && $3 == 78 && $4 == 71 {
            print ($17 * 256 + $18) * 65536 + $19 * 256 + $20 "x" ($21 * 256 + $22) * 65536 + $23 * 256 + $24 }'
}

# Prints the parts and the errors; the status is 1 when there are errors.
check() {
    local zip=$1 names text errors=() size= fps total=0 number=0 line kind count pause name files frames
    local frame found times rest
    names=$(zipinfo -1 "$zip") || return 1
    # The fourth column from the end of "zipinfo -l" is the method: stor, defN, defX...
    while read -r name; do
        errors+=("$name: compressed, it will be ignored")
    done < <(zipinfo "$zip" | awk '/^[-?]/ && $6 != "stor" && $NF != "desc.txt" { print $NF }')
    grep -qx desc.txt <<<"$names" || { echo "error: no desc.txt"; return 1; }
    text=$(unzip -p "$zip" desc.txt; echo x) # x keeps the last end of line
    [ "${text: -2:1}" = $'\n' ] || errors+=("desc.txt: the last line has no end of line, it will be ignored")
    text=${text%x}
    while IFS= read -r line; do
        number=$((number + 1))
        if [[ $line =~ ^([0-9]+)\ ([0-9]+)\ ([0-9]+)(\ [0-9]+)?$ ]]; then
            size=${BASH_REMATCH[1]}x${BASH_REMATCH[2]} fps=${BASH_REMATCH[3]}
            echo "$size, $fps frames per second"
        elif [[ -n $size && $line =~ ^([pcf])\ ([0-9]+)\ ([0-9]+)\ ([^ ]+) ]]; then
            kind=${BASH_REMATCH[1]} count=${BASH_REMATCH[2]} pause=${BASH_REMATCH[3]} name=${BASH_REMATCH[4]}
            files=$(grep "^$name/[^/][^/]*$" <<<"$names")
            frames=$(grep -v '/trim\.txt$\|/audio\.wav$' <<<"$files")
            [ -n "$frames" ] || errors+=("$name: no frame")
            if ! grep -qx "$name/trim.txt" <<<"$files"; then
                for frame in $frames; do
                    found=$(unzip -p "$zip" "$frame" | png_size)
                    [ "$found" = "$size" ] || errors+=("$frame: ${found:-not PNG}, not $size")
                done
            fi
            [ "$frames" = "$(sort <<<"$frames")" ] ||
                errors+=("$name: the frames are not in the order of their names")
            times="$count times"
            [ "$count" = 0 ] && times="until the end of the boot"
            [ "$count" = 1 ] && times=once
            count=$(grep -c . <<<"$frames")
            echo "part $name: type $kind, $count frames, $times, pause $pause"
            total=$((total + count))
        elif [[ -n $line && ! $line =~ ^(dynamic_colors|device_colors)\  ]]; then
            errors+=("desc.txt line $number: not understood")
        fi
    done < <(printf '%s' "$text"; [ "${text: -1}" = $'\n' ] || echo)
    for line in "${errors[@]}"; do echo "error: $line"; done
    echo "$total frames, ${#errors[@]} errors"
    [ ${#errors[@]} = 0 ]
}

case "$1/$#" in
pack/3)  pack "$2" "$3" ;;
check/2) check "$2" ;;
*)       echo "usage: bootanim pack DIRECTORY FILE.zip | check FILE.zip" >&2; exit 2 ;;
esac
