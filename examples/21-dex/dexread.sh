#!/bin/bash
# dexread.sh - read the tables of a DEX file with od and the arithmetic of the shell.
#
# Usage: dexread.sh [-f] [-l] [-s] [-m] [-c] FILE     (default: -f)
#   -f  header of each DEX, with the checksum and the signature computed again
#   -l  map list: all the sections of the file         -s  strings
#   -m  methods referred to by the file                -c  classes and methods that it defines
# Same options and same output as dexread.py, which is faster on large files.
set -euo pipefail
export LC_ALL=C
declare -A ITEMS=([0]=header [1]=string_id [2]=type_id [3]=proto_id [4]=field_id [5]=method_id
    [6]=class_def [7]=call_site_id [8]=method_handle [4096]=map_list [4097]=type_list
    [4098]=annotation_set_ref_list [4099]=annotation_set [8192]=class_data [8193]=code
    [8194]=string_data [8195]=debug_info [8196]=annotation [8197]=encoded_array
    [8198]=annotations_directory [61440]=hiddenapi_class_data)
HEADER=(file_size header_size endian_tag link_size link_off map_off string_ids_size
    string_ids_off type_ids_size type_ids_off proto_ids_size proto_ids_off field_ids_size
    field_ids_off method_ids_size method_ids_off class_defs_size class_defs_off data_size data_off)
declare -A H                    # the header of the current DEX
declare -a names                # strings already decoded

# The functions return their result in the variable R: a subshell for each number would be slow.

# u2 OFFSET, u4 OFFSET: read an unsigned number, little-endian
u2() { R=$((B[$1] | B[$1 + 1] << 8)); }
u4() { R=$((B[$1] | B[$1 + 1] << 8 | B[$1 + 2] << 16 | B[$1 + 3] << 24)); }
# uleb: read a ULEB128 at the offset POS, and move POS after it
uleb() {
    local shift=0 byte
    R=0
    while :; do
        byte=${B[POS]}
        R=$((R | (byte & 127) << shift)) shift=$((shift + 7)) POS=$((POS + 1))
        ((byte < 128)) && return
    done
}
# string INDEX: string_id -> offset -> length, then MUTF-8 with a final zero
string() {
    local text='' byte hex
    if [ -z "${names[$1]+x}" ]; then
        u4 $((H[string_ids_off] + 4 * $1)); POS=$R
        uleb
        while byte=${B[POS]}; ((byte)); do
            printf -v hex '\\x%02x' "$byte"
            text+=$hex POS=$((POS + 1))
        done
        printf -v "names[$1]" "$text"
    fi
    R=${names[$1]}
}
# type INDEX: type_id -> string
type_of() { u4 $((H[type_ids_off] + 4 * $1)); string "$R"; }
# method INDEX: sets CLASS, NAME and SIGNATURE
method() {
    local at=$((H[method_ids_off] + 8 * $1)) proto params args='' i n
    u2 "$at"; type_of "$R"; CLASS=$R
    u4 $((at + 4)); string "$R"; NAME=$R
    u2 $((at + 2)); proto=$((H[proto_ids_off] + 12 * R))
    u4 $((proto + 8)); params=$R
    if ((params)); then
        u4 "$params"; n=$R
        for ((i = 0; i < n; i++)); do u2 $((params + 4 + 2 * i)); type_of "$R"; args+=$R; done
    fi
    u4 $((proto + 4)); type_of "$R"
    SIGNATURE="($args)$R"
}
# adler32 START END: the checksum of zlib, two sums modulo 65521
adler32() {
    local a=1 b=0 i
    for ((i = $1; i < $2; i++)); do a=$((a + B[i])) b=$((b + a)) ; ((i % 4096)) || { a=$((a % 65521)) b=$((b % 65521)); }; done
    R=$(((b % 65521) << 16 | a % 65521))
}
show_header() {
    local end=$((base + H[file_size])) name sum text signature='' i
    u4 $((base + 8)); sum=$R
    adler32 $((base + 12)) "$end"
    [ "$R" = "$sum" ] && text=ok || text=BAD
    printf 'version          %s\nchecksum         %08x (%s)\n' "$version" "$sum" "$text"
    for ((i = 12; i < 32; i++)); do printf -v text '%02x' "${B[base + i]}"; signature+=$text; done
    sum=$(head -c "$end" "$dex" | tail -c $((H[file_size] - 32)) | sha1sum)
    [ "${sum%% *}" = "$signature" ] && text=ok || text=BAD
    echo "signature        $signature ($text)"
    for name in "${HEADER[@]}"; do
        case $name in *_off | endian_tag | link_size) ;; *) printf '%-16s %d\n' "$name" "${H[$name]}" ;; esac
    done
}
show_map() {
    local i n item kind size
    u4 "${H[map_off]}"; n=$R
    for ((i = 0; i < n; i++)); do
        item=$((H[map_off] + 4 + 12 * i))
        u2 "$item"; kind=$R; u4 $((item + 4)); size=$R; u4 $((item + 8))
        printf '%-24s %7d at 0x%06x\n' "${ITEMS[$kind]}" "$size" "$R"
    done
}
show_classes() {
    local i k offset index delta code next counts
    for ((i = 0; i < H[class_defs_size]; i++)); do
        offset=$((H[class_defs_off] + 32 * i))
        u4 "$offset"; type_of "$R"; echo "class $R"
        u4 $((offset + 24)); ((R)) || continue
        POS=$R counts=()
        for k in 0 1 2 3; do uleb; counts+=("$R"); done
        for ((k = 0; k < 2 * (counts[0] + counts[1]); k++)); do uleb; done
        for n in "${counts[@]:2}"; do
            index=0
            for ((k = 0; k < n; k++)); do
                uleb; delta=$R; uleb; uleb; code=$R next=$POS
                index=$((index + delta))
                method $index
                if ((code)); then
                    u2 "$code"; delta=$R; u4 $((code + 12))
                    echo "  $NAME$SIGNATURE: $delta registers, $R code units"
                else
                    echo "  $NAME$SIGNATURE: no code"
                fi
                POS=$next
            done
        done
    done
}

options='' file=''
for arg; do case $arg in -*) options+=${arg#-} ;; *) file=$arg ;; esac; done
if [ -z "$file" ] || [[ $options == *[!flsmc]* ]]; then sed -n '4,7p' "$0" | sed 's/^# //'; exit 2; fi
options=${options:-f}
dex=$(mktemp)
trap 'rm -f "$dex"' EXIT
if [ "$(head -c 2 "$file")" = PK ]; then unzip -p "$file" classes.dex >"$dex"; else cat "$file" >"$dex"; fi
B=($(od -An -v -tu1 "$dex"))    # the bytes of the file, in decimal
base=0
while ((base < ${#B[@]})); do
    version=$(head -c $((base + 7)) "$dex" | tail -c 7 | tr '\n' ' ')
    [ "${version% *}" = dex ] || { echo "dexread: no DEX at offset $base" >&2; exit 1; }
    version=${version#* } names=()
    for ((i = 0; i < ${#HEADER[@]}; i++)); do u4 $((base + 32 + 4 * i)); H[${HEADER[i]}]=$R; done
    echo "== DEX at offset $base"
    if [[ $options == *f* ]]; then show_header; fi
    if [[ $options == *l* ]]; then show_map; fi
    if [[ $options == *s* ]]; then
        for ((i = 0; i < H[string_ids_size]; i++)); do string $i; printf '%5d %s\n' $i "$R"; done
    fi
    if [[ $options == *m* ]]; then
        for ((i = 0; i < H[method_ids_size]; i++)); do
            method $i; printf '%5d %s.%s%s\n' $i "$CLASS" "$NAME" "$SIGNATURE"
        done
    fi
    if [[ $options == *c* ]]; then show_classes; fi
    base=$((base + H[file_size]))
done
