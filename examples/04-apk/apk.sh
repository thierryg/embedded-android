#!/bin/bash
# apk.sh - look inside an APK, byte by byte, without the SDK (the same thing as apk.py).
#
# Usage: apk.sh zip FILE         the entries: offset of the data, compression, sizes, name
#        apk.sh sign FILE        the APK signing block: schemes, algorithms, certificate, and a
#                                check of the digest of the content (not of the signature)
#        apk.sh manifest FILE    AndroidManifest.xml, decoded from binary XML
#
# Tools: od for the numbers, unzip for the compressed manifest, sha256sum and sha512sum.
set -euo pipefail
export LC_ALL=C
[ $# = 2 ] || { sed -n '4,7p' "$0" | cut -c3-; exit 1; }
file=$2

# num OFFSET BYTES: a little-endian number of the file, in the variable n.
num() { n=$(od -An -v -j "$1" -N "$2" -t u"$2" "$file"); n=$((n)); }
# hex OFFSET BYTES: bytes of the file as hexadecimal digits.
hex() { od -An -v -j "$1" -N "$2" -t x1 "$file" | tr -d ' \n'; }
# bytes OFFSET COUNT: a part of the file.
bytes() { tail -c +$(($1 + 1)) "$file" | head -c "$2" || true; }
# le32 NUMBER: a number as four little-endian bytes, in the form of printf.
le32() { printf '\\x%02x\\x%02x\\x%02x\\x%02x' $(($1 & 255)) $(($1 >> 8 & 255)) $(($1 >> 16 & 255)) $(($1 >> 24 & 255)); }

# directory: set "central" and "end", the start of the central directory and of its end record.
directory() {
    end=$(grep -obUaP 'PK\x05\x06' "$file" | tail -1 | cut -d: -f1)
    num $((end + 16)) 4; central=$n
}

# entries: one line "name method compressed size offset" for each entry of the archive.
entries() {
    local at=$central method packed size name name_len skip local_header
    while [ $at -lt "$end" ] && [ "$(hex $at 4)" = 504b0102 ]; do
        num $((at + 10)) 2; method=$n
        num $((at + 20)) 4; packed=$n
        num $((at + 24)) 4; size=$n
        num $((at + 28)) 2; name_len=$n
        num $((at + 30)) 2; skip=$n
        num $((at + 32)) 2; skip=$((skip + n))
        num $((at + 42)) 4; local_header=$n
        num $((local_header + 26)) 2; start=$((local_header + 30 + n))
        num $((local_header + 28)) 2; start=$((start + n))
        name=$(bytes $((at + 46)) $name_len)
        echo "$name $method $packed $size $start"
        at=$((at + 46 + name_len + skip))
    done
}

# content_digest START TOOL: the digest of schemes v2 and v3, a hash of the hashes of 1 MB chunks.
content_digest() {
    local start=$1 tool=$2 list count=0 i from size n
    list=$(mktemp)
    # The end record is hashed as if the signing block were not there.
    { bytes "$end" 16; printf "$(le32 "$start")"; tail -c +$((end + 21)) "$file"; } > "$list.record"
    for part in "0 $start $file" "$central $((end - central)) $file" \
                "0 $(stat -c %s "$list.record") $list.record"; do
        set -- $part
        for ((i = 0; i < $2; i += 1 << 20)); do
            size=$(($2 - i < 1 << 20 ? $2 - i : 1 << 20))
            { printf "\xa5$(le32 $size)"; tail -c +$(($1 + i + 1)) "$3" | head -c $size || true; } |
                $tool | cut -d' ' -f1 | sed 's/../\\x&/g' >> "$list"
            count=$((count + 1))
        done
    done
    { printf "\x5a$(le32 $count)"; printf "$(tr -d '\n' < "$list")"; } | $tool | cut -d' ' -f1
    rm "$list" "$list.record"
}

# show_signer START ID OFFSET: the first signer of a block v2 or v3.
show_signer() {
    local signed=$(($3 + 12)) digests certificates algorithm size digest name tool
    digests=$((signed + 4))
    num $((digests + 4)) 4; algorithm=$n
    num $((digests + 8)) 4; size=$n
    digest=$(hex $((digests + 12)) "$size")
    num $signed 4; certificates=$((digests + n))
    num $((certificates + 4)) 4; size=$n
    case $algorithm in
        257) name="RSA-PSS with SHA-256" ;;   258) name="RSA-PSS with SHA-512" ;;
        259) name="RSA PKCS#1 with SHA-256" ;; 260) name="RSA PKCS#1 with SHA-512" ;;
        513) name="ECDSA with SHA-256" ;;     514) name="ECDSA with SHA-512" ;;
        769) name="DSA with SHA-256" ;;       1057) name="RSA PKCS#1, fs-verity" ;;
        1059) name="ECDSA, fs-verity" ;;      1061) name="DSA, fs-verity" ;;
        1281) name="ML-DSA" ;;                *) name="?" ;;
    esac
    printf '  algorithm    0x%04x %s\n' "$algorithm" "$name"
    if [ "$2" != $((0x7109871a)) ]; then
        num $certificates 4; local after=$((certificates + 4 + n)) min
        num $after 4; min=$n
        num $((after + 4)) 4
        echo "  API levels   $min to $n"
    fi
    echo "  certificate  $size bytes, SHA-256 $(bytes $((certificates + 8)) "$size" | sha256sum | cut -d' ' -f1)"
    case $algorithm in
        257 | 259 | 513 | 769) tool=sha256sum ;;
        258 | 260 | 514) tool=sha512sum ;;
        *) return ;;
    esac
    if [ "$(content_digest "$1" $tool)" = "$digest" ]; then echo "  content      matches $digest"
    else echo "  content      DIFFERS FROM $digest"; fi
}

# sign: print what the signing block contains.
sign() {
    local v1=no size start at length id text
    if entries | grep '^META-INF/.*\.SF ' > /dev/null; then v1=yes; fi
    echo "scheme v1 (files META-INF/*.SF): $v1"
    # "APK Sig Block 42" in hexadecimal
    if [ "$(hex $((central - 16)) 16)" != 41504b2053696720426c6f636b203432 ]; then
        echo "no APK signing block"
        return
    fi
    num $((central - 24)) 8; start=$((central - n - 8))
    echo "APK signing block: $((central - start)) bytes at offset $start"
    at=$((start + 8))
    while [ $at -lt $((central - 24)) ]; do
        num $at 8; length=$n
        num $((at + 8)) 4; id=$n
        case $(printf %08x "$id") in
            7109871a) text="scheme v2" ;;
            f05368c0) text="scheme v3" ;;
            1b93ad61) text="scheme v3.1, key rotation for recent versions" ;;
            70e1c89f) text="scheme v3.2, hybrid with ML-DSA" ;;
            42726577) text="padding to a multiple of 4096 bytes" ;;
            *) text="unknown, ignored" ;;
        esac
        printf '0x%08x %6d bytes  %s\n' "$id" $((length - 4)) "$text"
        case $text in scheme*) show_signer $start "$id" $((at + 12)) ;; esac
        at=$((at + 8 + length))
    done
}

# w OFFSET, d OFFSET: numbers of 16 and 32 bits of the array of bytes X, in the variable n.
w() { n=$((X[$1] | X[$1 + 1] << 8)); }
d() { n=$((X[$1] | X[$1 + 1] << 8 | X[$1 + 2] << 16 | X[$1 + 3] << 24)); }

# pool OFFSET: read the pool of strings into the array "texts".
pool() {
    local count utf8 base i at size s c step k
    d $(($1 + 8)); count=$n
    d $(($1 + 16)); utf8=$((n & 0x100))
    d $(($1 + 20)); base=$(($1 + n))
    for ((i = 0; i < count; i++)); do
        d $(($1 + 28 + 4 * i)); at=$((base + n)); s=
        if [ $utf8 != 0 ]; then
            at=$((at + (X[at] & 128 ? 2 : 1))); size=${X[at]}; at=$((at + 1))
            if [ $((size & 128)) != 0 ]; then size=$(((size & 127) << 8 | X[at])); at=$((at + 1)); fi
            step=1
        else
            w $at; size=$n; at=$((at + 2)); step=2      # UTF-16: ASCII names in a manifest
        fi
        for ((k = 0; k < size; k++)); do
            printf -v c '\\x%02x' "${X[at + k * step]}"
            s+=$c
        done
        printf -v "texts[$i]" '%b' "$s"
    done
}

# value RAW TYPE DATA: the text of an attribute, in the variable v.
value() {
    case $2 in
        3) v=${texts[$3]} ;;
        1) printf -v v '@0x%08x' "$3" ;;
        18) v=true; [ "$3" != 0 ] || v=false ;;
        16) v=$(($3 >> 31 ? $3 - (1 << 32) : $3)) ;;
        *) if [ "$1" = 4294967295 ]; then printf -v v '0x%x' "$3"; else v=${texts[$1]}; fi ;;
    esac
}

# manifest: decode AndroidManifest.xml, a file of chunks that each have a type and a size.
manifest() {
    local at=8 depth=0 kind header size body line first step count i a raw prefix
    local -a X texts
    X=($(unzip -p "$file" AndroidManifest.xml | od -An -v -t u1))
    while [ $at -lt ${#X[@]} ]; do
        w $at; kind=$n
        w $((at + 2)); header=$n
        d $((at + 4)); size=$n
        body=$((at + header))
        case $kind in
        1) pool $at ;;
        258)                                            # start of an element
            d $((body + 4)); printf -v line '%*s<%s' $((2 * depth)) '' "${texts[n]}"
            w $((body + 8)); first=$n
            w $((body + 10)); step=$n
            w $((body + 12)); count=$n
            for ((i = 0; i < count; i++)); do
                a=$((body + first + i * step))
                d $a; prefix=android:; [ $n != 4294967295 ] || prefix=
                d $((a + 4)); prefix+=${texts[n]}
                d $((a + 8)); raw=$n
                d $((a + 16)); value $raw "${X[a + 15]}" $n
                line+=" $prefix=\"$v\""
            done
            echo "$line>"
            depth=$((depth + 1)) ;;
        259)                                            # end of an element
            depth=$((depth - 1))
            d $((body + 4)); printf '%*s</%s>\n' $((2 * depth)) '' "${texts[n]}" ;;
        esac
        at=$((at + size))
    done
}

directory
case $1 in
zip)
    printf '%10s %8s %10s %10s  %s\n' offset method packed size name
    entries | while read -r name method packed size start; do
        case $method in 0) method=stored ;; 8) method=deflate ;; esac
        printf '%10d %8s %10d %10d  %s\n' "$start" "$method" "$packed" "$size" "$name"
    done ;;
sign) sign ;;
manifest) manifest ;;
*) sed -n '4,7p' "$0" | cut -c3-; exit 1 ;;
esac
