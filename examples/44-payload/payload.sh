#!/bin/bash
# payload.sh - read, check and apply the payload of an A/B update, without any library.
#
# Usage: payload.sh info  FILE                       header, manifest, partitions, operations
#        payload.sh ops   FILE PARTITION             the operations of one partition
#        payload.sh apply FILE PARTITION NEW [OLD]   rebuild a partition image, as update_engine does
#        payload.sh diff  OLD NEW                    classify the blocks of NEW, as delta_generator does
#
# The same program as payload.py, with the same output. The protobuf manifest is decoded by awk
# from the list of its bytes; the images are rebuilt with dd, xz and bzip2.
set -euo pipefail
export LC_ALL=C
block=4096
names=(REPLACE REPLACE_BZ MOVE BSDIFF SOURCE_COPY SOURCE_BSDIFF ZERO DISCARD REPLACE_XZ PUFFDIFF
       BROTLI_BSDIFF ZUCCHINI LZ4DIFF_BSDIFF LZ4DIFF_PUFFDIFF REPLACE_ZSTD)
fail() { echo "payload: $*" >&2; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# bytes FILE OFFSET COUNT: a part of a file
bytes() { tail -c +$(($2 + 1)) "$1" | head -c "$3" || true; }
# integer FILE OFFSET SIZE big|little
integer() {
    local hex; hex=$(bytes "$1" "$2" "$3" | xxd -p)
    [ "$4" = big ] || hex=$(fold -w2 <<<"$hex" | tac | tr -d '\n')
    echo $((16#$hex))
}

# find_in_zip FILE: the offset of payload.bin, which is stored without compression
find_in_zip() {
    local at=0 size name_size extra_size name
    while :; do
        [ "$(bytes "$1" $at 4 | xxd -p)" = 504b0304 ] || fail "no payload.bin in this archive"
        size=$(integer "$1" $((at + 18)) 4 little)
        name_size=$(integer "$1" $((at + 26)) 2 little)
        extra_size=$(integer "$1" $((at + 28)) 2 little)
        name=$(bytes "$1" $((at + 30)) "$name_size" | tr -d '\0')
        at=$((at + 30 + name_size + extra_size))
        [ "$name" = payload.bin ] && { echo $at; return; }
        at=$((at + size))
    done
}

# [snippet:awk]
# decode < bytes: one line per value of the manifest, "path value", for example
#   m.18 2026-12-05            security_patch_level
#   p3.1 system                partition 3, its name
#   p3.8.5.1 4                 partition 3, operation 5, type 4 (SOURCE_COPY)
decode() {
    od -An -v -tu1 -w1 | awk '
    function varint(   value, power, byte) {        # moves the global position "at"
        value = 0; power = 1
        do { byte = b[at++]; value += (byte % 128) * power; power *= 128 } while (byte >= 128)
        return value
    }
    function string(size,   s) { s = ""; while (size-- > 0) s = s sprintf("%c", b[at++]); return s }
    function hex(size,   s) { s = ""; while (size-- > 0) s = s sprintf("%02x", b[at++]); return s }
    # kinds: how to read the fields of each message; a name in kind[] is a message, "s" a string
    function walk(end, type, path,   key, field, wire, size, k, n) {
        while (at < end) {
            key = varint(); field = int(key / 8); wire = key % 8
            if (wire == 0) { print path "." field, varint(); continue }
            if (wire == 1) { at += 8; continue }
            if (wire == 5) { at += 4; continue }
            size = varint(); k = kind[type "." field]
            if (k == "s") print path "." field, string(size)
            else if (k == "") print path "." field, hex(size)
            else {
                n = ++count[path "." field]
                walk(at + size, k, (k == "partition") ? "p" n : path "." field "." n)
            }
        }
    }
    BEGIN {
        kind["m.13"] = "partition"; kind["m.15"] = "dynamic"; kind["m.17"] = "apex"; kind["m.18"] = "s"
        kind["partition.1"] = "s"; kind["partition.6"] = "info"; kind["partition.7"] = "info"
        kind["partition.8"] = "operation"; kind["partition.17"] = "s"; kind["partition.18"] = "merge"
        kind["operation.4"] = "extent"; kind["operation.6"] = "extent"
        kind["merge.2"] = "extent"; kind["merge.3"] = "extent"
        kind["dynamic.1"] = "group"; kind["dynamic.4"] = "s"; kind["group.1"] = "s"; kind["group.3"] = "s"
        kind["apex.1"] = "s"; kind["dynamic.9"] = "group"
    }
    { b[NR - 1] = $1 }
    END { at = 0; walk(NR, "m", "m") }'
}
# [/snippet]

# open_payload FILE: sets file, start, version, manifest_size, signature_size, data, $tmp/manifest
open_payload() {
    file=$1 start=0
    [ "$(bytes "$file" 0 4 | xxd -p)" != 504b0304 ] || start=$(find_in_zip "$file")
    [ "$(bytes "$file" "$start" 4 | tr -d '\0')" = CrAU ] || fail "$file: not a payload"
    version=$(integer "$file" $((start + 4)) 8 big)
    manifest_size=$(integer "$file" $((start + 12)) 8 big)
    signature_size=$(integer "$file" $((start + 20)) 4 big)
    data=$((start + 24 + manifest_size + signature_size))
    bytes "$file" $((start + 24)) "$manifest_size" | decode > "$tmp/manifest"
}
# field PATH [DEFAULT]: one value of the manifest
field() { awk -v p="$1" -v d="${2:-}" '$1 == p { d = substr($0, length(p) + 2) } END { print d }' "$tmp/manifest"; }
# partition NAME: the prefix (p1, p2...) of a partition
partition() {
    awk -v n="$1" '$1 ~ /^p[0-9]+\.1$/ && $2 == n { sub(/\.1$/, "", $1); print $1; ok = 1; exit }
        END { exit !ok }' "$tmp/manifest" || fail "no partition $1"
}
# table PARTITION-PREFIX: its operations, "type offset length sha256 source-sha256 to from", "-" if absent
table() {
    awk -v p="$1.8." '
        index($1, p) == 1 {
            split(substr($1, length(p) + 1), a, "."); i = a[1]; if (i > n) n = i
            if (a[2] == 4 || a[2] == 6) { e[i, a[2], a[3], a[4]] = $2; if (a[3] > c[i, a[2]]) c[i, a[2]] = a[3] }
            else v[i, a[2]] = $2
        }
        function list(i, tag,   s, k) {
            s = ""
            for (k = 1; k <= c[i, tag]; k++) s = s (k > 1 ? "," : "") (e[i, tag, k, 1] + 0) "+" (e[i, tag, k, 2] + 0)
            return s == "" ? "-" : s
        }
        END { for (i = 1; i <= n; i++) printf "%d %d %d %s %s %s %s\n", v[i, 1], v[i, 2], v[i, 3],
                 (i, 8) in v ? v[i, 8] : "-", (i, 9) in v ? v[i, 9] : "-", list(i, 6), list(i, 4) }' "$tmp/manifest"
}

info() {
    local minor kind yes_no d compression name p
    open_payload "$1"
    minor=$(field m.12 0)
    if [ "$minor" = 0 ]; then kind=full
    elif grep -qE '^p[0-9]+\.6\.' "$tmp/manifest"; then kind=incremental
    else kind="partial, full images"; fi
    echo "format           CrAU version $version, manifest $manifest_size bytes, signature $signature_size bytes"
    echo "type             $kind (minor version $minor)"
    [ "$(field m.16 0)" = 0 ] && yes_no=no || yes_no=yes
    echo "partial update   $yes_no"
    echo "max timestamp    $(field m.14 0)"
    echo "security patch   $(field m.18 none)"
    if grep -q '^m\.15\.' "$tmp/manifest"; then
        d=m.15.1
        [ "$(field $d.2 0)" = 0 ] && yes_no=no || yes_no=yes
        [ "$(field $d.3 0)" = 0 ] && compression=no || compression=$(field $d.4 default)
        echo "snapshots        $yes_no, compression $compression, COW version $(field $d.5 0), compressed by $(field $d.7 0) bytes"
        awk -v p="$d.1." 'function out() { if (name != "") printf "group            %s, %d bytes\n", name, size }
            index($1, p) == 1 { split(substr($1, length(p) + 1), a, ".")
                if (a[1] != g) { out(); g = a[1]; name = ""; size = 0 }
                if (a[2] == 1) name = $2; if (a[2] == 2) size = $2 }
            END { out() }' "$tmp/manifest"
    fi
    printf '\n%-20s%12s%12s%12s%12s  source\n' partition size operations data COW
    awk -v names="${names[*]}" '
        BEGIN { split(names, name, " ") }
        # the lines of an operation follow each other: field 1 (its type) comes first
        $1 ~ /^p[0-9]+\./ {
            n = split(substr($1, 2), a, "."); p = a[1] + 0; if (p > last) last = p
            if (n == 2 && a[2] == 1) title[p] = $2
            else if (n == 2 && a[2] == 19) cow[p] = $2
            else if (a[2] == 6 && a[4] == 2) old[p] = substr($2, 1, 16)
            else if (a[2] == 7 && a[4] == 1) size[p] = $2
            else if (a[2] == 8) {
                if (a[3] > ops[p]) ops[p] = a[3]
                if (n == 4 && a[4] == 1) { t = $2 + 1; count[t]++ }
                if (n == 4 && a[4] == 3) { bytes[t] += $2; data[p] += $2 }
                if (n == 6 && a[4] == 6 && a[6] == 2) written[t] += $2
            }
        }
        END {
            for (p = 1; p <= last; p++) printf "%-20s%12d%12d%12d%12d  %s\n", title[p], size[p], ops[p], data[p], cow[p], p in old ? old[p] : "-"
            printf "\n%-20s%12s%12s%12s\n", "operation", "count", "blocks", "data"
            for (t = 1; t <= 15; t++) if (count[t]) printf "%-20s%12d%12d%12d\n", name[t], count[t], written[t], bytes[t]
        }' "$tmp/manifest"
}

ops() {
    local p i=0 type offset length sum source to from
    open_payload "$1"
    p=$(partition "$2")
    while read -r type offset length sum source to from; do
        printf '%-5d%-16s%8d  to %s  from %s\n' $i "${names[type]}" "$length" "${to//,/ }" "${from//,/ }"
        i=$((i + 1))
    done < <(table "$p")
}

# read_extents FILE LIST: the blocks of a list such as "12+3,40+1"
read_extents() {
    local e
    for e in ${2//,/ }; do dd if="$1" bs=$block skip="${e%+*}" count="${e#*+}" status=none; done
}
# write_extents FILE LIST < data
write_extents() {
    local e
    for e in ${2//,/ }; do dd of="$1" bs=$block seek="${e%+*}" count="${e#*+}" conv=notrunc iflag=fullblock status=none; done
}

apply() {
    local p i=0 type offset length sum source to from kind n e digest new=$3 old=${4:-}
    open_payload "$1"
    p=$(partition "$2")
    : > "$new"
    truncate -s "$(field "$p.7.1.1")" "$new"
    while read -r type offset length sum source to from; do
        kind=${names[type]}
        bytes "$file" $((data + offset)) "$length" > "$tmp/blob"
        [ "$sum" = - ] || [ "$(sha256sum < "$tmp/blob" | cut -d' ' -f1)" = "$sum" ] ||
            fail "operation $i ($kind): the hash of the data is wrong"
        case $kind in
        REPLACE) write_extents "$new" "$to" < "$tmp/blob" ;;
        REPLACE_XZ) xz -dc < "$tmp/blob" > "$tmp/raw"; write_extents "$new" "$to" < "$tmp/raw" ;;
        REPLACE_BZ) bzip2 -dc < "$tmp/blob" > "$tmp/raw"; write_extents "$new" "$to" < "$tmp/raw" ;;
        ZERO)
            n=0; for e in ${to//,/ }; do n=$((n + ${e#*+})); done
            head -c $((n * block)) /dev/zero | write_extents "$new" "$to" ;;
        SOURCE_COPY)
            [ -n "$old" ] || fail "operation $i ($kind): an incremental payload needs the old image"
            read_extents "$old" "$from" > "$tmp/raw"
            [ "$source" = - ] || [ "$(sha256sum < "$tmp/raw" | cut -d' ' -f1)" = "$source" ] ||
                fail "operation $i ($kind): wrong source, this payload was made for another build"
            write_extents "$new" "$to" < "$tmp/raw" ;;
        *) fail "operation $i: $kind is not implemented here" ;;
        esac
        i=$((i + 1))
    done < <(table "$p")
    digest=$(sha256sum < "$new" | cut -d' ' -f1)
    [ "$digest" = "$(field "$p.7.1.2")" ] || fail "the hash of the new partition is wrong"
    echo "$2: $i operations, sha256 $digest"
}

# sums FILE: the SHA-256 of every block, one per line
sums() { split -b $block --filter='sha256sum' "$1" | cut -d' ' -f1; }

diff_images() {
    awk -v zero="$(head -c $block /dev/zero | sha256sum | cut -d' ' -f1)" -v size=$block '
        NR == FNR { if (!($1 in where)) where[$1] = FNR; next }
        $1 == zero { zeros++; next }
        $1 in where { if (where[$1] == FNR) same++; else moved++; next }
        { fresh++ }
        function out(name, n, operation) { printf "%-12s%8d blocks%12d bytes  %s\n", name, n, n * size, operation }
        END { out("same place", same, "SOURCE_COPY"); out("moved", moved, "SOURCE_COPY")
              out("zero", zeros, "ZERO"); out("new", fresh, "REPLACE or a patch") }' <(sums "$1") <(sums "$2")
}

case "${1:-}:$#" in
info:2) info "$2" ;;
ops:3) ops "$2" "$3" ;;
apply:4 | apply:5) shift; apply "$@" ;;
diff:3) diff_images "$2" "$3" ;;
*) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 1 ;;
esac
