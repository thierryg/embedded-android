#!/bin/bash
# initrc.sh - initrc.py in bash and awk: read a tree of init scripts in the order of init.
#
# usage: initrc.sh ROOT trigger NAME      the commands of "on NAME", in the order of execution
#        initrc.sh ROOT services [CLASS]  the services: name, user, class, options, program
#        initrc.sh ROOT sockets           the sockets that init creates in /dev/socket
#        initrc.sh ROOT waits             the commands that make init wait
sdk=37
case $2 in trigger | services | sockets | waits) ;; *) sed -n '2,7s/^# \{0,1\}//p' "$0" >&2; exit 1 ;; esac
root=${1%/} request=$2 name=$3
declare -A done_files
files=()

# load PATH: remember a file and, after it, the files that it imports
load() {
    [ -z "${done_files[$1]}" ] && [ -f "$root$1" ] || return 0
    done_files[$1]=1
    files+=("$1")
    local import
    while read -r import; do
        load "$import"
    done < <(awk '$1 == "import" { gsub(/\$\{ro\.zygote\}/, "zygote64"); gsub(/\$\{ro\.hardware\}/, "cutf_cvm")
                                   print $2 }' "$root$1")
}
# directory PATH: the scripts of a directory; of NAME.rc and NAME.35rc, the highest level <= sdk
directory() {
    [ -d "$root$1" ] || return 0
    local file
    while read -r file; do load "$1/$file"; done < <(
        find "$root$1" -maxdepth 1 -name '*rc' -printf '%f\n' | sed -nE 's/^(.*)\.([0-9]*)rc$/\1 0\2 &/p' |
            awk -v sdk=$sdk '$2 + 0 <= sdk && (!($1 in best) || $2 + 0 > level[$1]) { best[$1] = $3; level[$1] = $2 + 0 }
                             END { for (b in best) print best[b] }' | LC_ALL=C sort)
}

load /system/etc/init/hw/init.rc
for partition in system system_ext vendor odm product; do directory "/$partition/etc/init"; done
for apex in $(LC_ALL=C ls "$root/apex" 2>/dev/null); do directory "/apex/$apex/etc"; done

# One line per section element: file, line, kind (on, service, item), text. Comments removed,
# continued lines joined.
sections() {
    local file
    for file in "${files[@]}"; do
        awk -v file="$file" '
            { if (!first) first = NR
              line = ""; more = 0
              for (i = 1; i <= NF; i++) {
                  if ($i ~ /^#/) break
                  if ($i == "\\" && (i == NF)) { more = 1; break }
                  line = line (line == "" ? "" : " ") $i
              }
              pending = pending (pending != "" && line != "" ? " " : "") line
              if (more) next
              number = first; first = 0; text = pending; pending = ""
              if (text == "") next
              split(text, w, " ")
              if (w[1] == "import") { open = 0; next }
              if (w[1] == "on" || w[1] == "service") { open = 1; print file "\t" number "\t" w[1] "\t" substr(text, length(w[1]) + 2) }
              else if (open) print file "\t" number "\titem\t" text }' "$root$file"
    done
}

case $request in
trigger)
    sections | awk -F'\t' -v name="$name" '
        $3 == "on" {
            n = split($4, event, / *&& */); show = 0; condition = ""
            for (i = 1; i <= n; i++)
                if (event[i] == name && !show) show = 1
                else condition = condition (condition == "" ? "" : " && ") event[i]
            if (show) print $1 ":" $2 (condition == "" ? "" : "   if " condition)
        }
        $3 == "service" { show = 0 }
        $3 == "item" && show { print "    " $4 }'
    ;;
services)
    sections | awk -F'\t' -v wanted="$name" '
        function flush(   list, flags, i) {
            if (service == "") return
            list = "," class ","
            if (wanted == "" || index(list, "," wanted ","))  {
                split("disabled oneshot critical updatable override", f, " ")
                for (i = 1; i <= 5; i++) if (f[i] in option) flags = flags (flags == "" ? "" : ",") f[i]
                printf "%s\001%s\001%-32.32s %-14.14s %-18.18s %-17.17s %s\n", service, file, service, user, class, flags == "" ? "-" : flags, program
            }
            service = ""
        }
        $3 == "on" { flush() }
        $3 == "service" {
            flush(); split($4, w, " "); service = w[1]; program = w[2]; file = $1
            user = "root"; class = "default"; delete option
        }
        $3 == "item" && service != "" {
            n = split($4, w, " "); option[w[1]]
            if (w[1] == "user") user = w[2]
            if (w[1] == "class") { class = w[2]; for (i = 3; i <= n; i++) class = class "," w[i] }
        }
        END { flush() }' | LC_ALL=C sort -s -t $'\001' -k1,1 -k2,2 | cut -d $'\001' -f 3
    ;;
sockets)
    sections | awk -F'\t' '
        $3 == "on" { service = "" }
        $3 == "service" { split($4, w, " "); service = w[1] }
        $3 == "item" && service != "" && $4 ~ /^socket / {
            n = split($4, w, " ")
            printf "%-28s %-15s %-5s %-10s %-10s %s\n", w[2], w[3], w[4], (n > 4 ? w[5] : "root"), (n > 5 ? w[6] : "root"), service
        }' | LC_ALL=C sort -u
    ;;
waits)
    sections | awk -F'\t' '
        $3 == "on" { split($4, w, " "); trigger = w[1]; number = $2; inside = 1 }
        $3 == "service" { inside = 0 }
        $3 == "item" && inside {
            split($4, w, " "); n = split($1, part, "/")
            if (w[1] ~ /^(exec|exec_start|wait|wait_for_prop|mount_all|perform_apex_config)$/)
                printf "%-16.16s %s:%s  %s\n", trigger, part[n], number, $4
        }'
    ;;
esac
