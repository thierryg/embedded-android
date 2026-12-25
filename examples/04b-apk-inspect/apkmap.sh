#!/bin/bash
# apkmap.sh - what ../04-apk leaves out of an APK: the map of the file, the signing block, resources.
#
# Usage: apkmap.sh layout FILE          every byte of the archive in order, and the alignments
#        apkmap.sh block FILE           all the pairs of the APK signing block, all the signers
#        apkmap.sh xml FILE ENTRY       a binary XML file, chunk by chunk
#        apkmap.sh table FILE           resources.arsc: pools, packages, types, configurations
#        apkmap.sh values FILE [ID]     the resources, or one of them (0x7f010000), with the offsets
#        apkmap.sh idsig FILE           FILE.idsig, the signature v4, and its hash tree computed again
#
# It prints the same thing as apkmap.py. The file is read once by od into an array of numbers, so
# this version is for small packages. Tools: od, unzip, sha256sum, awk, iconv.
set -euo pipefail
export LC_ALL=C
usage() { sed -n '4,9p' "$0" | cut -c3- >&2; exit 1; }
[ $# -ge 2 ] || usage
file=$2

declare -a X                    # the bytes that the functions w, d and q read
# load FILE: read a file into X
load() { X=($(od -An -v -t u1 "$1")); }
# w, d, q OFFSET: a little-endian number of 16, 32 or 64 bits, in the variable n
w() { n=$((X[$1] | X[$1 + 1] << 8)); }
d() { n=$((X[$1] | X[$1 + 1] << 8 | X[$1 + 2] << 16 | X[$1 + 3] << 24)); }
q() { local low; d "$1"; low=$n; d $(($1 + 4)); n=$((n << 32 | low)); }
# sha OFFSET SIZE: SHA-256 of a part of the file $source, in hexadecimal
source=$file
part() { { tail -c +$(($1 + 1)) "$source" | head -c "$2"; } 2>/dev/null || true; }
sha() { part "$1" "$2" | sha256sum | cut -d' ' -f1; }
# hexa OFFSET SIZE: the bytes themselves, in the variable h
hexa() { local i; h=; for ((i = $1; i < $1 + $2; i++)); do printf -v h '%s%02x' "$h" "${X[i]}"; done; }

# ---- the archive

# directory: set central and end, the start of the central directory and of its end record
directory() {
    end=$((${#X[@]} - 22))
    while [ "${X[end]} ${X[end + 1]} ${X[end + 2]} ${X[end + 3]}" != "80 75 5 6" ]; do end=$((end - 1)); done
    d $((end + 16)); central=$n
}
# text OFFSET SIZE: characters of the file, in the variable t
text() { local i c; t=; for ((i = $1; i < $1 + $2; i++)); do printf -v c '\\x%02x' "${X[i]}"; t+=$c; done; printf -v t '%b' "$t"; }
# entries: one line "local header, data, packed size, real size, method, flags, name", sorted
entries() {
    local at=$central local_header start packed size method flags length skip
    while d $at; [ $n = $((0x02014b50)) ]; do
        d $((at + 42)); local_header=$n
        w $((local_header + 26)); start=$((local_header + 30 + n))
        w $((local_header + 28)); start=$((start + n))
        d $((at + 20)); packed=$n
        d $((at + 24)); size=$n
        w $((at + 10)); method=$n
        w $((at + 8)); flags=$n
        w $((at + 28)); length=$n
        w $((at + 30)); skip=$n
        w $((at + 32)); skip=$((skip + n))
        text $((at + 46)) $length
        echo "$local_header $start $packed $size $method $flags $t"
        at=$((at + 46 + length + skip))
    done | sort -n
}
# signing_block: set block, the start of the APK signing block, or of the central directory
signing_block() {
    block=$central
    text $((central - 16)) 16
    [ "$t" = "APK Sig Block 42" ] || return 0
    q $((central - 24)); block=$((central - n - 8))
}

# alignment NUMBER: the greatest power of two that divides an offset, up to 64 KB, in n
alignment() { n=$(($1 == 0 ? 65536 : $1 & -$1)); [ $n -le 65536 ] || n=65536; }
# segments OFFSET: the smallest alignment of the loadable segments of an ELF file, in n
segments() {
    local header count i least=$((1 << 40))
    q $(($1 + 32)); header=$(($1 + n))
    w $(($1 + 56)); count=$n
    for ((i = 0; i < count; i++)); do
        d $((header + 56 * i)); [ $n = 1 ] || continue
        q $((header + 56 * i + 48)); [ $n -ge $least ] || least=$n
    done
    n=$least
}

layout() {
    local cursor=0 checks= local_header start packed size method flags name kind
    row() { printf '%9d %7s %8d  %-8s %6s  %s\n' "$@"; }
    # check CONDITION NAME TEXT
    check() { if (($1)); then checks+="ok   $2: $3"$'\n'; else checks+="BAD  $2: $3"$'\n'; fi; }
    signing_block
    row() { printf '%9s %7s %8s  %-8s %6s  %s\n' "$@"; }
    row start header data method align content
    while read -r local_header start packed size method flags name; do
        [ $cursor -ge "$local_header" ] || row $cursor - $((local_header - cursor)) - - "(gap)"
        case $method in 0) kind=stored ;; 8) kind=deflate ;; *) kind=$method ;; esac
        alignment "$start"
        row "$local_header" $((start - local_header)) "$packed" $kind $n "$name"
        cursor=$((start + packed + (flags & 8 ? 16 : 0)))   # bit 3: sizes written after the data
        case $name in
        resources.arsc) check "method == 0 && start % 4 == 0" $name "stored, at a multiple of 4" ;;
        lib/*.so)
            check "method == 0 && start % 16384 == 0" "$name" "stored, at a multiple of 16384"
            if [ "${X[*]:start:5}" = "127 69 76 70 2" ]; then
                segments "$start"
                check "n >= 16384" "$name" "ELF segments aligned on 16384"
            fi ;;
        esac
    done < <(entries)
    [ $cursor -ge $block ] || row $cursor - $((block - cursor)) - - "(gap)"
    [ $block -ge "$central" ] || row $block - $((central - block)) - - "APK signing block"
    row "$central" - $((end - central)) - - "central directory"
    row "$end" - $((${#X[@]} - end)) - - "end of central directory"
    printf '%s' "$checks"
}

# ---- the signing block

# scheme ID: the name of a pair, in t
scheme() {
    case $(printf %08x "$1") in
        7109871a) t="scheme v2" ;; f05368c0) t="scheme v3" ;; 1b93ad61) t="scheme v3.1" ;;
        70e1c89f) t="scheme v3.2" ;; 6dff800d) t="source stamp v2" ;; 2b09189e) t="source stamp v1" ;;
        42726577) t="padding" ;; 504b4453) t="dependencies, encrypted for the store" ;; *) t=unknown ;;
    esac
}
# algorithm NUMBER: the name of a signature algorithm, in t
algorithm() {
    local name
    case $(printf %04x "$1") in
        0101) name="RSA-PSS SHA-256" ;; 0102) name="RSA-PSS SHA-512" ;; 0103) name="RSA SHA-256" ;;
        0104) name="RSA SHA-512" ;; 0201) name="ECDSA SHA-256" ;; 0202) name="ECDSA SHA-512" ;;
        0301) name="DSA SHA-256" ;; 0421) name="RSA verity" ;; 0423) name="ECDSA verity" ;;
        0425) name="DSA verity" ;; 0501) name="ML-DSA" ;; *) name="?" ;;
    esac
    printf -v t '0x%04x %s' "$1" "$name"
}
# lineage START END: each level contains a certificate signed by the previous key
lineage() {
    local at=$(($1 + 4)) i=0 size signed length flags bit names
    local -a capability=("installed data" "shared UID" permission rollback auth)
    while [ $at -lt "$2" ]; do
        d $at; size=$n
        signed=$((at + 8)); i=$((i + 1))
        d $((at + 4)); d $((signed + n)); flags=$n
        d $signed; length=$n
        names=
        for bit in 0 1 2 3 4; do [ $((flags >> bit & 1)) = 0 ] || names+=", ${capability[bit]}"; done
        printf '      level %d    SHA-256 %s\n' $i "$(sha $((signed + 4)) "$length")"
        printf '                 0x%02x: %s\n' "$flags" "${names:2}"
        at=$((at + 4 + size))
    done
}
# attribute START END
attribute() {
    local number value=0 text
    d "$1"; number=$n
    if [ "$number" = $((0x3ba06f8c)) ]; then
        printf '    attribute    0x%08x proof of rotation\n' "$number"
        lineage $(($1 + 4)) "$2"
        return
    fi
    [ $(($2 - $1)) -lt 8 ] || { d $(($1 + 4)); value=$n; }
    case $(printf %08x "$number") in
        beeff00d) text="a signature of scheme v$value must exist" ;;
        559f8b02) text="a signature of scheme v3.1 must exist, from SDK $value" ;;
        bf940529) text="a signature of scheme v3.2 must exist, from SDK $value" ;;
        9f06b79c) text="a signature of scheme v3.2 must exist, up to SDK $value" ;;
        *) text="$(($2 - $1 - 4)) bytes" ;;
    esac
    printf '    attribute    0x%08x %s\n' "$number" "$text"
}
# each OFFSET FUNCTION: call FUNCTION START END for each piece of a sequence; set next, its end
each() {
    local at=$(($1 + 4)) stop size
    d "$1"; stop=$((at + n))
    while [ $at -lt $stop ]; do
        d $at; size=$n
        $2 $((at + 4)) $((at + 4 + size))
        at=$((at + 4 + size))
    done
    next=$stop
}
digest() { d "$1"; algorithm "$n"; hexa $(($1 + 8)) 16; echo "    digest       $t: $h..."; }
certificate() { echo "    certificate  $(($2 - $1)) bytes, SHA-256 $(sha "$1" $(($2 - $1)))"; }
signature() { d "$1"; algorithm "$n"; echo "    signature    $t, $(($2 - $1 - 8)) bytes"; }
# signer START END: signed data, versions of Android, signatures, public key
signer() {
    local after first
    count=$((count + 1)); echo "  signer $count"
    d "$1"; after=$(($1 + 4 + n))
    each $(($1 + 4)) digest
    each $next certificate
    if [ "$versions" = 1 ]; then
        d $next; first=$n
        d $((next + 4)); echo "    versions     SDK $first to $n"
        next=$((next + 8)); after=$((after + 8))
    fi
    each $next attribute
    each $after signature
    d $next; echo "    public key   $n bytes"
}
# stamp START: a second identity that signs the digests of the schemes
stamp() {
    local at=$(($1 + 4)) schemes=
    number() { d "$1"; schemes+=" $n"; }
    d $at; certificate $((at + 4)) $((at + 4 + n))
    each $((at + 4 + n)) number
    echo "    signs the digests of the schemes$schemes"
}
block() {
    local at length number versions count
    signing_block
    [ $block != "$central" ] || { echo "no APK signing block"; return; }
    echo "APK signing block: $((central - block)) bytes at $block"
    at=$((block + 8))
    while [ $at -lt $((central - 24)) ]; do
        q $at; length=$n
        d $((at + 8)); number=$n
        scheme "$number"
        printf 'pair 0x%08x %6d bytes  %s\n' "$number" $((length - 4)) "$t"
        case $t in
        scheme*)
            versions=1; [ "$number" != $((0x7109871a)) ] || versions=0
            count=0; each $((at + 12)) signer ;;
        "source stamp v2") stamp $((at + 12)) ;;
        esac
        at=$((at + 8 + length))
    done
}

# ---- the chunks of the resources

# strings OFFSET: the strings of a pool, in the array S
strings() {
    local count utf8 base i at size
    d $(($1 + 8)); count=$n
    d $(($1 + 16)); utf8=$((n & 0x100))
    d $(($1 + 20)); base=$(($1 + n))
    S=()
    for ((i = 0; i < count; i++)); do
        d $(($1 + 28 + 4 * i)); at=$((base + n))
        if [ $utf8 != 0 ]; then                 # the length in characters, then in bytes
            at=$((at + (X[at] & 128 ? 2 : 1))); size=${X[at]}; at=$((at + 1))
            if [ $((size & 128)) != 0 ]; then size=$(((size & 127) << 8 | X[at])); at=$((at + 1)); fi
            text $at $size
        else
            w $at; size=$n; at=$((at + 2))
            if [ $((size & 0x8000)) != 0 ]; then w $at; size=$(((size & 0x7fff) << 16 | n)); at=$((at + 2)); fi
            wide $at $((2 * size))
        fi
        S[i]=$t
    done
}
# wide OFFSET SIZE: characters in UTF-16, up to the first zero, in t
wide() {
    local i c plain=1
    t=
    for ((i = $1; i < $1 + $2; i += 2)); do
        [ $((X[i] | X[i + 1])) != 0 ] || break
        [ $((X[i] >> 7 | X[i + 1])) = 0 ] || plain=0
        printf -v c '\\x%02x\\x%02x' "${X[i]}" "${X[i + 1]}"
        t+=$c
    done
    if [ $plain = 1 ]; then printf -v t '%b' "${t//\\x00/}"; else t=$(printf '%b' "$t" | iconv -f UTF-16LE -t UTF-8); fi
}
# pool_line OFFSET: describe a pool, in t
pool_line() {
    local count styles
    d $(($1 + 8)); count=$n
    d $(($1 + 12)); styles=$n
    d $(($1 + 16)); [ $((n & 0x100)) = 0 ] && t=UTF-16 || t=UTF-8
    t="string pool, $count strings, $t, $styles styles"
}
# value TYPE DATA: the text of a Res_value, in v; T is the array of strings
value() {
    local signed=$(($2 >> 31 ? $2 - (1 << 32) : $2))
    case $1 in
    3) v="\"${T[$2]}\"" ;;
    1 | 7) printf -v v '@0x%08x' "$2" ;;
    2 | 8) printf -v v '?0x%08x' "$2" ;;
    4) v=$(awk -v s=$(($2 >> 31)) -v e=$(($2 >> 23 & 255)) -v m=$(($2 & 0x7fffff)) 'BEGIN {
            printf "%g", (s ? -1 : 1) * (e ? (1 + m / 2^23) * 2^(e - 127) : m * 2^-149) }') ;;
    5 | 6)
        local -a radix=(1 128 32768 8388608) unit=(px dp sp pt in mm)
        local scale=1; [ "$1" = 5 ] || { unit=(% %p); scale=100; }
        v=$(awk -v m=$((signed >> 8)) -v r="${radix[$2 >> 4 & 3]}" -v s=$scale 'BEGIN { printf "%g", m / r * s }')
        v+=${unit[$2 & 15]} ;;
    18) v=true; [ "$2" != 0 ] || v=false ;;
    28 | 29 | 30 | 31) printf -v v '#%08x' "$2" ;;
    16) v=$signed ;;
    *) printf -v v '0x%x' "$2" ;;
    esac
}

xml() {
    local at kind body size line a first step count number i
    local -a T ids=()
    unzip -p "$file" "$1" > "$tmp/raw"
    load "$tmp/raw"
    d 4; printf '%6d %6d  XML, %d bytes\n' 0 $n ${#X[@]}
    at=8
    while [ $at -lt ${#X[@]} ]; do
        w $at; kind=$n
        w $((at + 2)); body=$((at + n))
        d $((at + 4)); size=$n
        printf -v line '%6d %6d  ' $at "$size"
        case $kind in
        1) strings $at; T=("${S[@]}"); pool_line $at; echo "$line$t" ;;
        384)                                    # string number i is the attribute ids[i]
            for ((i = body; i < at + size; i += 4)); do d $i; ids+=("$n"); done
            echo "${line}resource map, ${#ids[@]} attributes" ;;
        256 | 257)
            [ $kind = 256 ] && line+=start || line+=end
            d $body; line+=" namespace ${T[n]}"
            d $((body + 4)); echo "$line = ${T[n]}" ;;
        258)
            d $((at + 8)); line+="line $n: "
            d $((body + 4)); echo "$line<${T[n]}>"
            w $((body + 8)); first=$n
            w $((body + 10)); step=$n
            w $((body + 12)); count=$n
            for ((a = body + first; a < body + first + step * count; a += step)); do
                d $((a + 4)); number=$n
                d $((a + 16)); value "${X[a + 15]}" $n
                printf '%15s %s 0x%08x type 0x%02x = %s\n' "" "${T[number]}" "${ids[number]:-0}" "${X[a + 15]}" "$v"
            done ;;
        259) d $((body + 4)); echo "$line</${T[n]}>" ;;
        260) d $body; value 3 $n; echo "${line}text $v" ;;
        *) printf '%schunk 0x%04x\n' "$line" "$kind" ;;
        esac
        at=$((at + size))
    done
}

# configuration OFFSET: the qualifiers of a ResTable_config, in t
configuration() {
    local at=$1 size
    local -a sides=("?" port land square)
    d "$1"; size=$n
    t=
    # number OFFSET WIDTH: a field in n; false if it is zero or absent in this version
    number() { [ $(($1 + $2)) -le "$size" ] || return 1; if [ "$2" = 2 ]; then w $((at + $1)); else n=${X[at + $1]}; fi; [ $n != 0 ]; }
    letters() { printf -v l "\\x$(printf %02x $((n & 255)))\\x$(printf %02x $((n >> 8)))"; }
    local l
    ! number 4 2 || t+="-mcc$n"
    ! number 6 2 || t+="-mnc$n"
    ! number 8 2 || { letters; t+="-$l"; }
    ! number 10 2 || { letters; t+="-r$l"; }
    ! number 28 1 || case $((n >> 6)) in 0) printf -v l 'layout0x%02x' $n; t+="-$l" ;; 1) t+=-ldltr ;; *) t+=-ldrtl ;; esac
    ! number 30 2 || t+="-sw${n}dp"
    ! number 32 2 || t+="-w${n}dp"
    ! number 34 2 || t+="-h${n}dp"
    ! number 12 1 || t+="-${sides[n]}"
    ! number 29 1 || case $n in 16) t+=-notnight ;; 32) t+=-night ;; *) printf -v l 'uimode0x%02x' $n; t+="-$l" ;; esac
    ! number 14 2 || case $n in 65534) t+=-anydpi ;; 65535) t+=-nodpi ;; *) t+="-${n}dpi" ;; esac
    ! number 24 2 || t+="-v$n"
    t=${t:1}; t=${t:-default}
}
# type_entries OFFSET: the arrays I (index) and O (offset) of the entries of a type chunk
type_entries() {
    local flags=${X[$1 + 9]} count base index i
    d $(($1 + 12)); count=$n
    d $(($1 + 16)); base=$(($1 + n))
    w $(($1 + 2)); index=$(($1 + n))
    I=() O=()
    for ((i = 0; i < count; i++)); do
        if [ $((flags & 1)) != 0 ]; then        # sparse: pairs (index, offset / 4), sorted
            w $((index + 4 * i)); I+=("$n")
            w $((index + 4 * i + 2)); O+=($((base + 4 * n)))
        elif [ $((flags & 2)) != 0 ]; then      # 16 bits: offset / 4
            w $((index + 2 * i)); [ $n = 65535 ] || { I+=($i); O+=($((base + 4 * n))); }
        else                                    # 32 bits
            d $((index + 4 * i)); [ $n = 4294967295 ] || { I+=($i); O+=($((base + n))); }
        fi
    done
}
# entry OFFSET: the variables name, form and v of a ResTable_entry
entry() {
    local flags m first count parent list= key
    w $(($1 + 2)); flags=$n
    if [ $((flags & 8)) != 0 ]; then            # compact: 8 bytes in all
        w "$1"; name=${K[n]}; form=compact
        d $(($1 + 4)); value $((flags >> 8)) $n
        return
    fi
    d $(($1 + 4)); name=${K[n]}
    w "$1"; first=$(($1 + n))
    if [ $((flags & 1)) = 0 ]; then             # full: the entry, then a Res_value
        form=full
        d $((first + 4)); value "${X[first + 3]}" $n
        return
    fi
    d $(($1 + 8)); parent=$n
    d $(($1 + 12)); count=$n
    for ((m = first; m < first + 12 * count; m += 12)); do
        d $m; printf -v key ', 0x%08x=' $n
        d $((m + 8)); value "${X[m + 7]}" $n
        list+=$key$v
    done
    form=map v=
    [ "$parent" = 0 ] || printf -v v 'parent 0x%08x ' "$parent"
    v+="{${list:2}}"
}

# walk table|values [ID]: read resources.arsc
walk() {
    local at=12 kind body size line step package= type i m id name form config v text
    local -a S T K TYPES I O
    unzip -p "$file" resources.arsc > "$tmp/raw"
    load "$tmp/raw"
    if [ "$1" = table ]; then d 8; m=$n; d 4; printf '%6d %6d  table, %d package(s)\n' 0 $n "$m"; fi
    while [ $at -lt ${#X[@]} ]; do
        w $at; kind=$n
        w $((at + 2)); body=$((at + n))
        d $((at + 4)); size=$n; step=$size
        printf -v line '%6d %6d  ' $at "$size"
        case $kind in
        1)
            pool_line $at; text=$t
            [ -n "$package" ] || { strings $at; T=("${S[@]}"); text="values: $text"; }
            line+=$text ;;
        512)                                    # a package contains the next chunks
            d $((at + 8)); package=$n; step=$((body - at))  # 0 is a shared library
            d $((at + 268)); strings $((at + n)); TYPES=("${S[@]}")
            d $((at + 276)); strings $((at + n)); K=("${S[@]}")
            wide $((at + 12)) 256; printf -v text 'package 0x%02x %s' $package "$t"
            line+=$text ;;
        514)
            type=${X[at + 8]}
            printf -v text 'type 0x%02x %s, varies with:' "$type" "${TYPES[type - 1]}"
            for ((i = body; i < at + size; i += 4)); do d $i; printf -v m ' 0x%x' $n; text+=$m; done
            line+=$text ;;
        513)
            type=${X[at + 8]}
            type_entries $at
            form="32-bit offsets"
            [ $((X[at + 9] & 2)) = 0 ] || form="16-bit offsets"
            [ $((X[at + 9] & 1)) = 0 ] || form=sparse
            configuration $((at + 20)); config=$t
            line+="  $config: ${#I[@]} values, $form"
            if [ "$1" = values ]; then
                for i in "${!I[@]}"; do
                    id=$((package << 24 | type << 16 | I[i]))
                    [ -z "${2:-}" ] || [ $id = $(($2)) ] || continue
                    entry "${O[i]}"
                    printf '0x%08x %s/%s\n  %6d %-7s %s: %s\n' $id "${TYPES[type - 1]}" "$name" "${O[i]}" $form "$config" "$v"
                done
            fi ;;
        515)
            text=
            for ((i = body; i < at + size; i += 260)); do
                d $i; wide $((i + 4)) 256; printf -v m ', 0x%02x %s' $n "$t"; text+=$m
            done
            line+="shared libraries: ${text:2}" ;;
        516) wide $((at + 8)) 512; line+="overlayable \"$t\""; step=$((body - at)) ;;
        517)
            d $((at + 8)); printf -v text 'policy 0x%02x:' $n
            for ((i = body; i < at + size; i += 4)); do d $i; printf -v m ' 0x%08x' $n; text+=$m; done
            line+=$text ;;
        *) printf -v text 'chunk 0x%04x' "$kind"; line+=$text ;;
        esac
        [ "$1" = values ] || printf '%s\n' "$line"
        at=$((at + step))
    done
}

# ---- the signature v4

# merkle_root SALT: the root of the hash tree of fs-verity; SALT is in hexadecimal
merkle_root() {
    local salt=$1 size i
    while [ $((${#salt} % 128)) != 0 ]; do salt+=00; done   # padded to a block of SHA-256
    cp "$file" "$tmp/level"
    while :; do
        truncate -s %4096 "$tmp/level"
        size=$(stat -c %s "$tmp/level")
        for ((i = 0; i < size; i += 4096)); do
            { printf '%b' "$(sed 's/../\\x&/g' <<<"$salt")"
              dd if="$tmp/level" bs=4096 skip=$((i / 4096)) count=1 status=none; } | sha256sum | cut -c1-64
        done > "$tmp/hashes"
        printf '%b' "$(sed 's/../\\x&/g' "$tmp/hashes" | tr -d '\n')" > "$tmp/level"
        [ "$(stat -c %s "$tmp/level")" != 32 ] || break
    done
    cat "$tmp/hashes"
}
idsig() {
    local hashing=8 size salt length root text at stop i version algorithm digest certificate number=0
    source=$file.idsig
    load "$source"
    d 0; version=$n
    d 4; size=$n
    d $((hashing + 5)); length=$n; hexa $((hashing + 9)) $length; salt=$h
    hexa $((hashing + size - 32)) 32; root=$h
    d $hashing
    echo "version $version, hash algorithm $n, blocks of $((1 << X[hashing + 4])) bytes, salt of $length bytes"
    [ "$(merkle_root "$salt")" = "$root" ] && text="matches the file" || text=WRONG
    echo "root hash    $root, $text"
    at=$((hashing + size + 4))
    d $((at - 4)); stop=$((at + n))
    while [ $at -lt $stop ]; do
        if [ $number != 0 ]; then               # the other signers: v3.1, v3.2
            d $at; scheme $n; printf 'block 0x%08x %s\n' $n "$t"
            at=$((at + 8))
        fi
        hexa $((at + 4)) 16; echo "  digest of the package  $h..."
        d $at; at=$((at + 4 + n))
        d $at; echo "  certificate  $n bytes, SHA-256 $(sha $((at + 4)) $n)"
        for i in 1 2 3; do d $at; at=$((at + 4 + n)); done
        d $at; algorithm $n
        d $((at + 4)); echo "  signature    $t, $n bytes"
        at=$((at + 8 + n)); number=$((number + 1))
    done
    n=0; [ $stop -ge ${#X[@]} ] || d $stop
    echo "hash tree    $n bytes"
}

tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT
case $1 in
layout | block) load "$file"; directory; "$1" ;;
xml) [ $# = 3 ] || usage; xml "$3" ;;
table | values) walk "$1" "${3:-}" ;;
idsig) idsig ;;
*) usage ;;
esac
