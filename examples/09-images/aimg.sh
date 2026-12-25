#!/bin/bash
# aimg.sh - look inside the images of Android, with od, dd, and openssl (the twin of aimg.py)
#
# Usage: aimg.sh info FILE [SLOT] | extract FILE NAME OUT | unsparse FILE OUT | verify VBMETA
set -euo pipefail
export LC_ALL=C
algorithms=(NONE SHA256_RSA2048 SHA256_RSA4096 SHA256_RSA8192 SHA512_RSA2048 SHA512_RSA4096
            SHA512_RSA8192 MLDSA65 MLDSA87)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

die() { echo "$*" >&2; exit 1; }

# [snippet:read]
# num FILE OFFSET BYTES [COUNT] [big]: COUNT numbers of 1, 2, 4, or 8 bytes, little-endian by default
num() { od -An -v -w"$(($3 * ${4:-1}))" -tu"$3" --endian="${5:-little}" -j "$2" -N "$(($3 * ${4:-1}))" "$1"; }
# bytes FILE OFFSET SIZE: this part of the file on the standard output
bytes() { dd if="$1" iflag=skip_bytes,count_bytes skip="$2" count="$3" bs=1M status=none; }
# str FILE OFFSET SIZE: a string that ends at the first zero
str() { bytes "$1" "$2" "$3" | tr '\0' '\n' | head -n 1; }
# hex FILE OFFSET SIZE: the bytes in hexadecimal
hex() { bytes "$1" "$2" "$3" | od -An -v -tx1 | tr -d ' \n'; }
# [/snippet]

# round SIZE UNIT: round up
round() { echo $((($1 + $2 - 1) / $2 * $2)); }
# mib SIZE: a size in MiB with one decimal
mib() { local t=$(($1 * 10 / 1048576)); echo "$((t / 10)).$((t % 10))"; }

# content FILE OFFSET: name a format by its first bytes
content() {
    case $(hex "$1" "$2" 6) in
        02214c18*) echo lz4 ;;
        1f8b*) echo gzip ;;
        d00dfeed*) echo "device tree" ;;
        303730373031) echo cpio ;;
        *)  if [ "$(hex "$1" $(($2 + 0x202)) 4)" = 48647253 ]; then echo bzImage
            elif [ "$(hex "$1" $(($2 + 0x38)) 4)" = 41524d64 ]; then echo "arm64 Image"
            else echo data; fi ;;
    esac
}

# boot_parts FILE: fill title and parts ("name offset size") of boot.img or init_boot.img
boot_parts() {
    local kernel ramdisk version signature=0 patch=none offset=4096 name size
    read -r kernel ramdisk version _ < <(num "$1" 8 4 4)
    read -r header_version < <(num "$1" 40 4)
    [ "$header_version" = 4 ] && read -r signature < <(num "$1" 1580 4)
    [ $((version & 2047)) = 0 ] ||
        patch=$((2000 + (version >> 4 & 127)))-$(printf %02d $((version & 15)))
    title=("boot image, header version $header_version"
        "Android $((version >> 25)).$((version >> 18 & 127)).$((version >> 11 & 127)), patch level $patch"
        "cmdline: $(str "$1" 44 1536)")
    parts=()
    for name in kernel ramdisk signature; do
        size=${!name}
        [ "$size" = 0 ] || parts+=("$name $offset $size")
        offset=$((offset + $(round "$size" 4096)))
    done
}

# vendor_boot_parts FILE: the same for vendor_boot.img
vendor_boot_parts() {
    local version page ramdisk header dtb table=0 entries=0 entry_size=0 bootconfig=0
    local start dtb_at table_at i size offset kind kinds=(none platform recovery dlkm)
    read -r version page _ _ ramdisk < <(num "$1" 8 4 5)
    read -r header dtb < <(num "$1" 2096 4 2)
    [ "$version" = 4 ] && read -r table entries entry_size bootconfig < <(num "$1" 2112 4 4)
    start=$(round "$header" "$page")
    dtb_at=$((start + $(round "$ramdisk" "$page")))
    table_at=$((dtb_at + $(round "$dtb" "$page")))
    parts=()
    for ((i = 0; i < entries; i++)); do
        read -r size offset kind < <(num "$1" $((table_at + i * entry_size)) 4 3)
        name=$(str "$1" $((table_at + i * entry_size + 12)) 32)
        parts+=("${name:-${kinds[kind]}} $((start + offset)) $size")
    done
    [ "$entries" != 0 ] || parts+=("ramdisk $start $ramdisk")
    [ "$dtb" = 0 ] || parts+=("dtb $dtb_at $dtb")
    [ "$bootconfig" = 0 ] || parts+=("bootconfig $((table_at + $(round "$table" "$page"))) $bootconfig")
    title=("vendor boot image, header version $version" "cmdline: $(str "$1" 28 2048)")
}

# [snippet:super]
# super_metadata FILE [SLOT]: fill partitions ("name group sectors+target+first ..."), groups
super_metadata() {
    local f=$1 magic max slots start major minor size tables i name group first count
    read -r magic _ < <(num "$f" 4096 4 2)
    [ "$magic" = $((0x616C4467)) ] || die "$f: no geometry of super"
    read -r max slots < <(num "$f" $((4096 + 40)) 4 2)
    start=$((4096 * 3 + ${2:-0} * max))
    read -r major minor < <(num "$f" $((start + 4)) 2 2)
    read -r size < <(num "$f" $((start + 8)) 4)
    checksum=ok
    zero_field_sum "$f" 4096 52 8 || checksum=WRONG
    zero_field_sum "$f" "$start" "$size" 12 || checksum=WRONG
    read -r tables < <(num "$f" $((start + 44)) 4)
    [ "$(bytes "$f" $((start + size)) "$tables" | sha256sum | cut -d' ' -f1)" = \
        "$(hex "$f" $((start + 48)) 32)" ] || checksum=WRONG

    # The four descriptors of tables: offset, number of entries, size of an entry
    local at=($(num "$f" $((start + 80)) 4 12)) extents=()
    tables=$((start + size))
    for ((i = 0; i < at[4]; i++)); do
        extents+=("$(num "$f" $((tables + at[3] + i * at[5])) 4 6)")   # length and first sector: 64 bits
    done
    groups=() partitions=()
    for ((i = 0; i < at[7]; i++)); do
        groups+=("$(str "$f" $((tables + at[6] + i * at[8])) 36) $(num "$f" $((tables + at[6] + i * at[8] + 40)) 8)")
    done
    for ((i = 0; i < at[1]; i++)); do
        name=$(str "$f" $((tables + at[0] + i * at[2])) 36)
        read -r _ first count group < <(num "$f" $((tables + at[0] + i * at[2] + 36)) 4 4)
        line="$name ${groups[group]%% *}"
        for ((; count > 0; count--, first++)); do
            local e=(${extents[first]})
            line+=" $((e[0] + (e[1] << 32)))+${e[2]}+$((e[3] + (e[4] << 32)))"
        done
        partitions+=("$line")
    done
    device_size=$(num "$f" $((tables + at[9] + 16)) 8 | tr -d ' ')
    description="metadata $major.$minor, $slots slots of $max bytes, checksums $checksum"
}
# [/snippet]

# zero_field_sum FILE OFFSET SIZE FIELD: is FIELD the SHA-256 of the structure with FIELD at zero?
zero_field_sum() {
    local sum
    sum=$({ bytes "$1" "$2" "$4"; head -c 32 /dev/zero; bytes "$1" $(($2 + $4 + 32)) $(($3 - $4 - 32)); } | sha256sum)
    [ "${sum%% *}" = "$(hex "$1" $(($2 + $4)) 32)" ]
}

# show_super FILE SLOT: print the metadata as a table
show_super() {
    local line name rest e size used=0 where
    super_metadata "$1" "$2"
    echo "super image, $description"
    for line in "${partitions[@]}"; do
        read -r name _ rest <<< "$line"
        size=0 where=
        for e in $rest; do
            IFS=+ read -r length kind first <<< "$e"
            size=$((size + length * 512))
            [ "$kind" = 0 ] && where+=" $first+$length" || where+=" zero+$length"
        done
        used=$((used + size))
        [ -n "$where" ] || where=" -"
        printf '  %-16s %7s MiB %s\n' "$name" "$(mib $size)" "$where"
    done
    for line in "${groups[@]}"; do
        read -r name size <<< "$line"
        [ "$size" = 0 ] && where="no limit" || where="$(mib "$size") MiB"
        printf '  group %-36s %s\n' "$name" "$where"
    done
    echo "  used $(mib $used) of $(mib "$device_size") MiB"
}

# [snippet:sparse]
# sparse_chunks FILE: print the block size and the number of blocks, then "type blocks offset"
sparse_chunks() {
    local header chunk_header block blocks count offset kind length total i
    read -r _ _ header chunk_header < <(num "$1" 4 2 4)
    read -r block blocks count < <(num "$1" 12 4 3)
    echo "$block $blocks $count"
    offset=$header
    for ((i = 0; i < count; i++)); do
        read -r kind _ < <(num "$1" "$offset" 2 2)
        read -r length total < <(num "$1" $((offset + 4)) 4 2)
        case $kind in
            51905) kind=raw ;; 51906) kind=fill ;; 51907) kind="don't_care" ;; 51908) kind=crc32 ;;
        esac
        echo "$kind $length $((offset + chunk_header))"
        offset=$((offset + total))
    done
}

# repeat HEX SIZE: SIZE bytes made of these four bytes, by doubling a file
repeat() {
    printf '%b' "$(sed 's/../\\x&/g' <<< "$1")" > "$work/fill"
    while [ "$(stat -c %s "$work/fill")" -lt "$2" ]; do
        cat "$work/fill" "$work/fill" > "$work/fill2"
        mv "$work/fill2" "$work/fill"
    done
    head -c "$2" "$work/fill"
}

# unsparse FILE OUT: write the raw image; skipped blocks become holes
unsparse() {
    local block blocks kind length offset at=0 word
    {
        read -r block blocks _
        : > "$2"
        truncate -s $((block * blocks)) "$2"
        while read -r kind length offset; do
            case $kind in
                raw) bytes "$1" "$offset" $((length * block)) |
                    dd of="$2" oflag=seek_bytes seek=$((at * block)) bs=1M conv=notrunc status=none ;;
                fill) word=$(hex "$1" "$offset" 4)
                    [ "$word" = 00000000 ] || repeat "$word" $((length * block)) |
                        dd of="$2" oflag=seek_bytes seek=$((at * block)) bs=1M conv=notrunc status=none ;;
            esac
            at=$((at + length))
        done
    } < <(sparse_chunks "$1")
}
# [/snippet]

# [snippet:vbmeta]
# vbmeta_struct FILE: fill the array m with the fields of the header; the blocks go to files in $work
vbmeta_struct() {
    local f=$1 offset=0
    if [ "$(hex "$f" 0 4)" != 41564230 ]; then                     # not AVB0: is there a footer?
        offset=$(($(stat -L -c %s "$f") - 64))
        [ "$(hex "$f" "$offset" 4)" = 41564266 ] || return 1
        read -r offset < <(num "$f" $((offset + 20)) 8 1 big)
    fi
    m=($(num "$f" $((offset + 12)) 8 2 big) $(num "$f" $((offset + 28)) 4 1 big)
       $(num "$f" $((offset + 32)) 8 11 big) $(num "$f" $((offset + 120)) 4 1 big))
    # m: 0 auth size, 1 aux size, 2 algorithm, 3-4 hash, 5-6 signature, 7-8 key, 9-10 metadata of
    #    the key, 11-12 descriptors, 13 rollback index, 14 flags
    bytes "$f" $((offset + 256)) "${m[0]}" > "$work/auth"
    bytes "$f" $((offset + 256 + m[0])) "${m[1]}" > "$work/aux"
    { bytes "$f" "$offset" 256; cat "$work/aux"; } > "$work/signed"
    algorithm=${algorithms[m[2]]}
    bytes "$work/aux" "${m[7]}" "${m[8]}" > "$work/key"
    key=none
    [ "${m[8]}" = 0 ] || key=$(sha1sum < "$work/key" | cut -c1-12)
}

# descriptors: decode $work/aux into lines "type|name|value..."
descriptors() {
    local a=$work/aux at=${m[11]} end=$((m[11] + m[12])) tag length b k v s d
    while [ "$at" -lt "$end" ]; do
        read -r tag length < <(num "$a" "$at" 8 2 big)
        b=$((at + 16))
        case $tag in
            0)  read -r k v < <(num "$a" $b 8 2 big)
                echo "property|$(str "$a" $((b + 16)) "$k")|$(str "$a" $((b + 17 + k)) "$v")" ;;
            1)  read -r size tree < <(num "$a" $((b + 4)) 8 2 big)
                read -r k s d < <(num "$a" $((b + 88)) 4 3 big)
                echo "hashtree|$(str "$a" $((b + 164)) "$k")|$size|$(str "$a" $((b + 56)) 32)|$(
                    hex "$a" $((b + 164 + k)) "$s")|$(hex "$a" $((b + 164 + k + s)) "$d")|$tree" ;;
            2)  read -r size < <(num "$a" $b 8 1 big)
                read -r k s d < <(num "$a" $((b + 40)) 4 3 big)
                echo "hash|$(str "$a" $((b + 116)) "$k")|$size|$(str "$a" $((b + 8)) 32)|$(
                    hex "$a" $((b + 116 + k)) "$s")|$(hex "$a" $((b + 116 + k + s)) "$d")" ;;
            3)  echo "cmdline||$(str "$a" $((b + 8)) $((length - 8)))" ;;
            4)  read -r location k v < <(num "$a" $b 4 3 big)
                echo "chain|$(str "$a" $((b + 76)) "$k")|$location|$(
                    bytes "$a" $((b + 76 + k)) "$v" | sha1sum | cut -c1-12)" ;;
        esac
        at=$((b + length))
    done
}
# [/snippet]

# show_vbmeta: print what vbmeta_struct found
show_vbmeta() {
    local type name a b c d
    echo "vbmeta, $algorithm, key $key, rollback index ${m[13]}, flags ${m[14]}"
    descriptors | while IFS='|' read -r type name a b c d _; do
        case $type in
            property|cmdline) printf '  %-9s %s = %s\n' "$type" "$name" "$a" ;;
            chain) printf '  %-9s %s location %s key %s\n' "$type" "$name" "$a" "$b" ;;
            *) printf '  %-9s %s %s bytes %s %s\n' "$type" "$name" "$a" "$b" "${d:0:16}" ;;
        esac
    done
}

# info FILE [SLOT]: recognize the image and describe it
info() {
    local part name offset size
    case $(hex "$1" 0 8) in
        3aff26ed*)
            {
                read -r block blocks count
                echo "sparse image, $count chunks, $blocks blocks of $block bytes"
                head -n 20 | while read -r kind length _; do
                    printf '  %-10s %8s blocks\n' "${kind/_/ }" "$length"
                done
            } < <(sparse_chunks "$1") ;;
        41564230*) vbmeta_struct "$1"; show_vbmeta ;;
        414e44524f494421 | 564e4452424f4f54)
            if [ "$(hex "$1" 0 1)" = 41 ]; then boot_parts "$1"; else vendor_boot_parts "$1"; fi
            printf '%s\n' "${title[0]}"
            printf '  %s\n' "${title[@]:1}"
            for part in "${parts[@]}"; do
                read -r name offset size <<< "$part"
                printf '  %-10s offset %9s size %9s  %s\n' "$name" "$offset" "$size" "$(content "$1" "$offset")"
            done
            if vbmeta_struct "$1"; then show_vbmeta; fi ;;
        *)  [ "$(hex "$1" 4096 4)" = 67446c61 ] || die "$1: unknown image"
            show_super "$1" "${2:-0}" ;;
    esac
}

# extract FILE NAME OUT: copy one part of a boot image, or one partition of super
extract() {
    local line name offset size e found=
    case $(hex "$1" 0 8) in
        414e44524f494421) boot_parts "$1" ;;
        564e4452424f4f54) vendor_boot_parts "$1" ;;
        *)  super_metadata "$1"
            parts=()
            for line in "${partitions[@]}"; do
                read -r name _ line <<< "$line"
                for e in $line; do
                    IFS=+ read -r size _ offset <<< "$e"
                    parts+=("$name $((offset * 512)) $((size * 512))")
                done
            done ;;
    esac
    for line in "${parts[@]}"; do
        read -r name offset size <<< "$line"
        [ "$name" = "$2" ] || continue
        [ -n "$found" ] || : > "$3"
        found=1
        bytes "$1" "$offset" "$size" >> "$3"
    done
    [ -n "$found" ] || die "$1: no part $2"
}

# [snippet:verify]
# signature_ok: check the signature of the structure that vbmeta_struct has read
signature_ok() {
    local name=${algorithm%%_*} bits sum
    name=${name,,}
    sum=$(${name}sum < "$work/signed")
    [ "${sum%% *}" = "$(hex "$work/auth" "${m[3]}" "${m[4]}")" ] || return 1
    # OpenSSL wants the public key in ASN.1: a sequence of the modulus and the exponent
    read -r bits < <(num "$work/key" 0 4 1 big)
    cat > "$work/key.conf" << EOF
asn1=SEQUENCE:key
[key]
algorithm=SEQUENCE:type
key=BITWRAP,SEQUENCE:numbers
[type]
algorithm=OID:rsaEncryption
parameter=NULL
[numbers]
n=INTEGER:0x$(hex "$work/key" 8 $((bits / 8)))
e=INTEGER:0x010001
EOF
    openssl asn1parse -genconf "$work/key.conf" -noout -out "$work/key.der"
    bytes "$work/auth" "${m[3]}" "${m[4]}" > "$work/hash"
    bytes "$work/auth" "${m[5]}" "${m[6]}" > "$work/signature"
    openssl pkeyutl -verify -pubin -keyform DER -inkey "$work/key.der" -in "$work/hash" \
        -sigfile "$work/signature" -pkeyopt "digest:$name" > /dev/null 2>&1
}

# salted ALGORITHM SALT FILE OFFSET SIZE: hash the salt, then a part of a file
salted() {
    local tool="${1}sum"
    [ "$1" = blake2b-256 ] && tool="b2sum -l 256"
    { printf '%b' "$(sed 's/../\\x&/g' <<< "$2")"; bytes "$3" "$4" "$5"; } | $tool | cut -d' ' -f1
}

# verify FILE [KEY] [MARGIN]: verify a vbmeta structure, then everything that it vouches for
verify() {
    local folder name=${1##*/} margin=${3:-} state=ok result=0 lines type part a b c d e line first
    folder=$(dirname "$1")
    vbmeta_struct "$1" || die "$1: no vbmeta"
    signature_ok && [ "${2:-$key}" = "$key" ] || { state=WRONG; result=1; }
    echo "$margin${name%.img}: signature $state, $algorithm, key $key, rollback index ${m[13]}"
    lines=$(descriptors)
    while IFS='|' read -r type part a b c d e; do
        case $type in
            chain) verify "$folder/$part.img" "$b" "$margin  " || result=1 ;;
            hash)
                [ "$(salted "$b" "$c" "$folder/$part.img" 0 "$a")" = "$d" ] && state=ok || { state=WRONG; result=1; }
                echo "$margin  $part: hash of $a bytes $state" ;;
            hashtree)
                [ "${#partitions[@]}" != 0 ] || super_metadata "$folder/super.img"
                line=$(printf '%s\n' "${partitions[@]}" | grep "^${part}_a ")
                first=${line##*+}
                # The first block of the tree is its root; dm-verity checks the others when they are read.
                [ "$(salted "$b" "$c" "$folder/super.img" $((first * 512 + e)) 4096)" = "$d" ] &&
                    state=ok || { state=WRONG; result=1; }
                echo "$margin  $part: root of the hash tree $state ($b)" ;;
        esac
    done <<< "$lines"
    return $result
}
# [/snippet]

partitions=()
case ${1:-}/$# in
    info/2|info/3) info "$2" "${3:-0}" ;;
    extract/4) extract "$2" "$3" "$4" ;;
    unsparse/3) unsparse "$2" "$3" ;;
    verify/2) verify "$2" ;;
    *) sed -n '2,4s/^# \{0,1\}//p' "$0"; exit 1 ;;
esac
