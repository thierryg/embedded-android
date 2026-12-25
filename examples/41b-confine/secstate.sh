#!/bin/bash
# secstate.sh - report the security state of a running Android device.
#
# Usage: secstate.sh [--save FILE]     take a snapshot of the device, then print the report
#        secstate.sh SNAPSHOT          report from a snapshot saved before
#
# Same options and same output as secstate.py: security modules, options of the kernel and
# sysctls compared with expected.txt, namespaces per process, privileges, cgroups.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
usage() { sed -n '2,8s/^# \{0,1\}//p' "$0" >&2; exit 1; }
[ $# -le 2 ] || usage
case ${1:-} in
-h|--help) usage ;;
--save) [ $# = 2 ] || usage; file=$2 ;;
*) [ $# -le 1 ] || usage; file=${1:-} ;;
esac
if [ -z "$file" ]; then
    file=$(mktemp)
    trap 'rm -f "$file"' EXIT
fi
if [ $# != 1 ]; then
    (cd "$here"; . ../lib.sh; push snapshot.sh; sh_root "sh $T/snapshot.sh; rm -f $T/snapshot.sh") > "$file"
fi
grep -qx '#end' "$file" || { echo "secstate: the snapshot is not complete" >&2; exit 1; }

# section NAME: the lines of one section of the snapshot
section() { awk -v name="#$1" '/^#[a-z]+$/ { on = $0 == name; next } on' "$file"; }

modules() {
    local active order
    active=$(section lsm | sed -n 1p)
    order=$(section config | sed -n 's/^CONFIG_LSM="\(.*\)"/\1/p')
    echo "== security modules"
    echo "active: ${active//,/ }"
    echo "in CONFIG_LSM, not in the kernel:$(tr ',' '\n' <<<"$order" | grep -vxF "$(tr ',' '\n' <<<"$active")" | sed 's/^/ /' | tr -d '\n')"
    [ "$(section lsm | sed -n 2p)" = 1 ] && echo "SELinux: enforcing" || echo "SELinux: PERMISSIVE"
    echo "SafeSetID: $(section lsm | sed -n '3p' | grep . || echo 0) rules"
}

# compare KIND TITLE: the values come first on the input of awk, as NAME|VALUE, then expected.txt
compare() {
    case $1 in
    config) section config | sed -n 's/^\(CONFIG_[A-Za-z0-9_]*\)=/\1|/p' ;;
    sysctl) section sysctl | sed 's|^/proc/sys/||; s/:/|/; :a; s|^\([^|]*\)/|\1.|; ta' ;;
    esac | awk -F'|' -v kind="$1" -v title="$2" '
        FNR == NR { value[$1] = $2; next }
        $1 != kind { next }
        {
            v = $2 in value ? value[$2] : kind == "config" ? "n" : "absent"
            if (index("," $3 ",", "," v ",")) { same++; next }
            name = $2; sub(/^CONFIG_/, "", name)
            out = out sprintf("%-33s %3s  %s\n", name, v, $4); differ++
        }
        END { printf "== %s: %d as advised, %d different\n%s", title, same, differ, out }' - "$here/expected.txt"
}

namespaces() {
    echo "== namespaces"
    section namespaces | awk '
        BEGIN { n = split("mnt net uts cgroup ipc pid time user", kinds) }
        $2 == "->" { split($1, p, "/"); total[p[5]]++; if (!((p[5], $3) in count)) different[p[5]]++
                     if (++count[p[5], $3] > most[p[5]]) most[p[5]] = count[p[5], $3] }
        END {
            for (i = 1; i <= n; i++) {
                k = kinds[i]
                if (total[k]) printf "%-7s %3d different, %d of %d processes in the first\n", k, different[k], most[k], total[k]
                else none = none " " k
            }
            print "not in the kernel:" none
        }'
}

privileges() {
    echo "== privileges"
    section status | sed 's|^/proc/\([0-9]*\)/status:\([A-Za-z]*\):[[:space:]]*|\1\t\2\t|' | awk -F'\t' '
        { value[$1, $2] = $3; fields[$1]++ }
        END {
            for (p in fields) if (fields[p] == 5) {
                users++
                split(value[p, "Uid"], uid, " ")
                if (value[p, "Seccomp"] == 2) filter++
                if (value[p, "CapEff"] ~ /^0+$/) none++
                if (uid[1] == 0) { root++; if (value[p, "CapEff"] == "000001ffffffffff") print "name", value[p, "Name"] }
            }
            printf "count %d processes, %d as root, %d with a seccomp filter, %d without capability\n", users, root, filter, none
        }' | LC_ALL=C sort -u | awk '
        $1 == "count" { sub(/^count /, ""); print; next }
        { sub(/^name /, ""); full = full " " $0 }
        END { print "root with all the capabilities:" full }'
}

cgroups() {
    echo "== cgroups"
    section cgroups | sed 's|^/sys/fs/cgroup/||' | awk -F'[/:]' '
        { group = $1 "/" $2 "/" $3 }
        !(group in seen) { seen[group]; groups[$1]++ }
        !(($1, $2) in user) { user[$1, $2]; users[$1]++ }
        $4 == "cgroup.freeze" && $5 == 1 { frozen[$1]++ }
        $4 == "memory.current" { memory[$1] += $5 }
        $4 == "memory.max" && $5 != "max" { max++ }
        $4 == "memory.high" && $5 != "max" { high++ }
        END {
            split("system apps", tops, " ")
            for (i = 1; i <= 2; i++) { t = tops[i]
                printf "%-7s %d users, %d groups, %d frozen, %d MB\n", t, users[t], groups[t], frozen[t], int(memory[t] / 1048576) }
            printf "memory.max set in %d groups, memory.high in %d\n", max, high
        }'
}

modules
compare config "options of the kernel"
compare sysctl sysctls
namespaces
privileges
cgroups
