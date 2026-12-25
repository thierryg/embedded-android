#!/system/bin/sh
# snapshot.sh - runs in Android, as root: one line per process that has an executable file.
#
# Columns: pid, parent, user ID, SELinux context, executable, separated by spaces. Kernel
# threads have no executable and are left out. The list of the APEX modules follows, because a
# path /apex/NAME/... does not say which partition the module comes from.
cd /proc
for p in [0-9]*; do
    exe=$(readlink $p/exe 2>/dev/null) && [ -n "$exe" ] || continue
    set -- $(grep -E '^(PPid|Uid):' $p/status 2>/dev/null) x x x x
    echo "$p $2 $4 $(tr -d '\0' < $p/attr/current 2>/dev/null) $exe"
done
grep '<apex-info ' /apex/apex-info-list.xml
