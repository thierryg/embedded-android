#!/system/bin/sh
# session.sh [-p PACKAGE] FILE... - runs on the device: install one application from several files.
#
# With -p, the files are added to an application that is already installed. All or nothing: if one
# file is refused, the application stays as it was.
base=
if [ "$1" = -p ]; then base="-p $2"; shift 2; fi
id=$(pm install-create -r -t $base | grep -o '[0-9][0-9]*')
for file in "$@"; do
    # The name of the part is free; the system reads the real one in the manifest.
    pm install-write "$id" "${file##*/}" "$file" || { pm install-abandon "$id"; exit 1; }
done
pm install-commit "$id"
