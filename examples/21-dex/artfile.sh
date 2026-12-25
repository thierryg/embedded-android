#!/bin/bash
# artfile.sh FILE... - tell what a file of ART is, and print its header.
#
#   .dex            magic, version, sizes; every DEX of a container (see dexread.sh)
#   .vdex           sections and checksums of the DEX files
#   .odex, .oat     ELF file whose .rodata section begins with an OAT header; its key-value store
#   .art            image of a heap: addresses, boot image that it depends on
#   .prof           profile: sections and DEX files that it describes
#
# Same output as artfile.py. Each number is read with od, so the files can be large.
set -eu # no pipefail: head closes its pipe early on purpose
export LC_ALL=C
VDEX_SECTIONS=(checksums "dex files" "verifier deps" "type lookup tables")
PROFILE_SECTIONS=("dex files" "extra descriptors" classes methods "aggregation counts"
    "classes no preload" processes "process startup classes")
IMAGE_TYPES=("boot image" "boot image extension" "app image" "runtime image")
ISAS=(none arm arm64 thumb2 riscv64 x86 x86_64)

# u SIZE OFFSET [COUNT]: read unsigned numbers of the file $F, little-endian
u() { od -An -v -tu"$1" -w"$(($1 * ${3:-1}))" -j "$2" -N "$(($1 * ${3:-1}))" "$F" | tr -s ' ' | sed 's/^ //'; }
# text OFFSET: read a string that ends with a zero
text() { tail -c +$(($1 + 1)) "$F" | head -c 4096 | tr '\0' '\n' | { IFS= read -r line || :; printf '%s' "$line"; } }
usage() { sed -n '2,10{s/^# \{0,1\}//;p}' "$0" >&2; exit 1; }

# One line per DEX: since version 041 a file can contain several.
dex() {
    local offset=0 total size f
    total=$(stat -c %s "$F")
    while ((offset < total)) && [ "$(head -c $((offset + 3)) "$F" | tail -c 3 | tr -d '\0')" = dex ]; do
        read -ra f <<<"$(u 4 $offset 26)"
        size=${f[8]}
        printf '  dex %s at %d: %d bytes, checksum %08x, %d classes, %d methods\n' \
            "$(text $((offset + 4)))" "$offset" "$size" "${f[2]}" "${f[24]}" "${f[22]}"
        offset=$((offset + size))
    done
}

# Magic, version, number of sections, then (kind, offset, size) for each section.
vdex() {
    local i kind offset size
    echo "  vdex $(text 4)"
    for ((i = 0; i < $(u 4 8); i++)); do
        read -r kind offset size <<<"$(u 4 $((12 + 12 * i)) 3)"
        echo "  ${VDEX_SECTIONS[kind]}: $size bytes at $offset"
        if ((kind == 0)); then
            echo "    $(printf '%08x ' $(u 4 "$offset" $((size / 4))) | sed 's/ $//')"
        fi
    done
}

# Find .rodata in the section headers of the ELF file: the OAT header is its beginning.
oat() {
    local table entry count names strings i section name base=0 f size
    table=$(u 8 40)
    read -r entry count names <<<"$(u 2 58 3)"
    strings=$(u 8 $((table + entry * names + 24)))
    for ((i = 0; i < count; i++)); do
        section=$((table + entry * i))
        name=$(text $((strings + $(u 4 $section))))
        case $name in .rodata | .text | .gnu_debugdata)
            echo "  section $name: $(u 8 $((section + 32))) bytes" ;;
        esac
        [ "$name" != .rodata ] || base=$(u 8 $((section + 24)))
    done
    read -ra f <<<"$(u 4 "$base" 19)"
    if ((f[0] != 0x0a74616f)); then echo "  no OAT header"; return; fi # "oat\n"
    printf '  oat %s for %s, checksum %08x, %d dex files\n' "$(text $((base + 4)))" \
        "${ISAS[f[3]]}" "${f[2]}" "${f[5]}"
    # The key-value store: pairs of strings, each with a final zero, up to its size.
    size=${f[18]}
    tail -c +$((base + 77)) "$F" | head -c "$size" | tr '\0' '\n' | awk '
        skip && $0 == "" { next }           # two values are padded with zeros
        { skip = 0 }
        !value { key = $0; value = 1; next }
        { value = 0; skip = key ~ /^(apex-versions|dex2oat-cmdline)$/ }
        key ~ /^(compilation-reason|compiler-filter|concurrent-copying|debuggable)$/ {
            print "  " key " = " $0 }'
}

# The fields of GlobalImageHeader.
art() {
    local f
    read -ra f <<<"$(u 4 0 18)"
    echo "  art $(text 4): ${IMAGE_TYPES[f[17]]}, ${f[3]} component(s)"
    printf '  address %08x, %d bytes reserved, checksum %08x, checksum of the oat %08x\n' \
        "${f[4]}" "${f[2]}" "${f[5]}" "${f[6]}"
    ((f[12] == 0)) || printf '  needs the boot image %08x-%08x, checksum %08x\n' \
        "${f[11]}" $((f[11] + f[12])) "${f[14]}"
}

# Magic, version, number of sections; the section of the DEX files is not compressed.
prof() {
    local version kind=unknown i n section offset size inflated position checksum types methods
    version=$(text 4)
    case $version in 016) kind="boot image" ;; 015) kind=application ;; esac
    echo "  profile $version ($kind)"
    for ((i = 0; i < $(u 4 8); i++)); do
        read -r section offset size inflated <<<"$(u 4 $((12 + 16 * i)) 4)"
        echo "  ${PROFILE_SECTIONS[section]}: $size bytes$( ((!inflated)) || echo ", $inflated inflated")"
        ((section == 0)) || continue
        position=$((offset + 2))
        for ((n = $(u 2 "$offset"); n > 0; n--)); do
            read -r checksum types methods <<<"$(u 4 $position 3)"
            size=$(u 2 $((position + 12)))
            printf '    %s: checksum %08x, %d types, %d methods\n' \
                "$(tail -c +$((position + 15)) "$F" | head -c "$size")" "$checksum" "$types" "$methods"
            position=$((position + 14 + size))
        done
    done
}

[ $# -gt 0 ] || usage
for F in "$@"; do
    # Choose the reader from the first four bytes.
    case $(head -c 4 "$F" | od -An -tx1 | tr -d ' \n') in
        6465780a) name=DEX reader=dex ;;
        76646578) name=VDEX reader=vdex ;;
        7f454c46) name=ELF reader=oat ;;
        6172740a) name="ART image" reader=art ;;
        70726f00) name="ART profile" reader=prof ;;
        *) name=unknown reader=: ;;
    esac
    echo "$(basename "$F"): $name, $(stat -c %s "$F") bytes"
    $reader
done
