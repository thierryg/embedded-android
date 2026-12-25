#!/bin/bash
# boot_timeline.sh - boot_timeline.py in bash and awk: the timeline of the last boot.
#
# usage: boot_timeline.sh GETPROP EVENTS       two files, or "-" for nothing
#    GETPROP   output of "getprop"
#    EVENTS    output of "logcat -d -b events -v monotonic"
[ $# = 2 ] || { sed -n '2,6s/^# \{0,1\}//p' "$0" >&2; exit 1; }

# read_file PATH: the file, or nothing for "-"
read_file() { [ "$1" = - ] || cat "$1"; }

# properties: "date in ns, name" of the milestones of init
properties() {
    read_file "$1" | awk -F'[][]' '
        { prop[$2] = $4 }
        END {
            n = split("early-init init late-init early-fs fs post-fs late-fs post-fs-data " \
                      "zygote-start early-boot boot", stage, " ")
            m = split("ueventd logd servicemanager vold apexd surfaceflinger bootanim zygote", service, " ")
            p = "ro.boottime."
            if (prop[p "init"]) {
                t = prop[p "init"];               printf "%d init first stage\n", t
                t += prop[p "init.first_stage"];  printf "%d init SELinux stage\n", t
                t += prop[p "init.selinux"];      printf "%d init second stage\n", t
            }
            for (i = 1; i <= n; i++) if ((p "event." stage[i]) in prop)
                printf "%d on %s\n", prop[p "event." stage[i]], stage[i]
            for (i = 1; i <= m; i++) if ((p service[i]) in prop)
                printf "%d service %s\n", prop[p service[i]], service[i]
            if ((p "event.sys-boot-completed-set") in prop)
                printf "%d sys.boot_completed=1\n", prop[p "event.sys-boot-completed-set"]
        }'
}

# events: the same for the milestones of the framework
events() {
    read_file "$1" | awk '
        BEGIN {
            split("start preload_start preload_end system_run pms_start pms_ready ams_ready enable_screen", b, " ")
            for (i in b) wanted["boot_progress_" b[i]]
            wanted["sf_stop_bootanim"]; wanted["wm_boot_animation_done"]
            wanted["uc_finish_user_unlocked_completed"]
        }
        match($0, / I [a-z_]+ *: /) {
            name = substr($0, RSTART + 3, RLENGTH - 5); sub(/ +$/, "", name)
            split($1, t, ".")
            if (name in wanted) printf "%d %s\n", t[1] * 1000000000 + substr(t[2] "000000000", 1, 9), name
        }'
}

{ properties "$1"; events "$2"; } | LC_ALL=C sort -k1,1n -k2 | awk '
    { ms = int($1 / 1000000); $1 = ""
      printf "%4d.%03d  +%5d ms %s\n", int(ms / 1000), ms % 1000, ms - previous, $0; previous = ms }'
