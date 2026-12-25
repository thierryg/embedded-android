#!/bin/bash
# real.sh - incremental payload sizes between real releases of the kernel partitions
# Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
: "${REPO:?}" "${AA_WORK:?}"
G=$AA_WORK/g44; R=$G/gkirel; T=$G/otatools/bin
P=$REPO/examples/44-payload/payload.py
gen() { # NAME SRC DST FILE EXTRA...
  local name=$1 src=$2 dst=$3 f=$4; shift 4
  local old=(); [ "$src" = none ] || old=(-old_partitions="$R/$src/$f" -minor_version=9)
  /usr/bin/time -f "%e s, %M KB" -o "$R/t" nice "$T/delta_generator" -major_version=2 -partition_names=p -new_partitions="$R/$dst/$f" "${old[@]}" \
    -max_threads=4 -out_file="$R/$name.bin" "$@" > "$R/$name.log" 2>&1 || { echo "FAILED $name"; tail -3 "$R/$name.log"; return; }
  printf '%-28s %10d bytes  %s\n' "$name" "$(stat -c %s "$R/$name.bin")" "$(cat "$R/t")"
}
for f in boot.img boot-lz4.img system_dlkm.erofs.img; do
  n=${f%%.*}; echo "== $f"
  for i in 09r1 12r1 12r6; do truncate -s %4096 "$R/$i/$f"; done
  gen $n-full none 12r6 $f
  gen $n-respin 12r1 12r6 $f
  gen $n-quarter 09r1 12r6 $f
done
f=system_dlkm.erofs.img
gen dlkm-quarter-lz4diff 09r1 12r6 $f -enable_lz4diff=true -erofs_compression_param=lz4hc,9
gen dlkm-quarter-nozucchini 09r1 12r6 $f -enable_zucchini=false
gen boot-quarter-nozucchini 09r1 12r6 boot.img -enable_zucchini=false
gen boot-full-zstd none 12r6 boot.img -enable_replace_zstd=true
for i in boot-quarter boot-respin system_dlkm-respin system_dlkm-quarter dlkm-quarter-lz4diff; do echo "== $i"; $P info "$R/$i.bin" | sed -n '/^operation/,$p'; done
