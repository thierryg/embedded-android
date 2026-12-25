#!/bin/bash
# get-tools.sh - download trace_processor_shell of the Perfetto project and verify its checksum.
#
# The address and the checksum are those of https://get.perfetto.dev/trace_processor for Linux x86-64.
cd "$(dirname "$0")" && . ../env.sh
version=v60.0
sum=57f1f64decc7be0b8251d9ad15e2917efbb737c0ca7b320ad3211a419f3f20cf
dir=$AA_WORK/tools/perfetto
file=$dir/trace_processor_shell
[ -x "$file" ] && exit 0
mkdir -p "$dir"
curl -fsSL -o "$file.part" \
    "https://commondatastorage.googleapis.com/perfetto-luci-artifacts/$version/linux-amd64/trace_processor_shell"
echo "$sum  $file.part" | sha256sum -c --quiet || { rm "$file.part"; exit 1; }
chmod +x "$file.part" && mv "$file.part" "$file"
