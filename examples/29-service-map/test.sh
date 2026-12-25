#!/bin/bash
# test.sh - collects the services of the device, then compares the two versions of svcmap.
cd "$(dirname "$0")" && . ../lib.sh
work=$(mktemp -d)

# same LABEL ARGS...: svcmap.py and svcmap.sh must print the same thing, with the same status.
same() {
    local label=$1 py=0 sh=0; shift
    python3 svcmap.py "$@" >"$work/py" 2>&1 || py=$?
    bash svcmap.sh "$@" >"$work/sh" 2>&1 || sh=$?
    expect "$label: same output" "^same $py$" "$(cmp "$work/py" "$work/sh" && echo "same $sh")"
}

# --- on the host, with two small maps
printf '%s\n' 'audio|android.media.IAudioService|system_server|audio_service' \
    'wallpaper|android.app.IWallpaperManager|system_server|wallpaper_service' \
    'opal|org.example.opal.IOpalManager|/system_ext/bin/opald|opal_service' >"$work/a"
printf '%s\n' 'opal|org.example.opal.IOpalManager|system_server|opal_service' \
    'audio|android.media.IAudioService|system_server|audio_service' 'cpuinfo||system_server|' >"$work/b"
same "diff" diff "$work/a" "$work/b"
expect "a service removed" "^- wallpaper \(system_server\)" "$(cat "$work/py")"
expect "a service added" "^\+ cpuinfo" "$(cat "$work/py")"
expect "a service in another process" "^\* opal: /system_ext/bin/opald -> system_server" "$(cat "$work/py")"
same "no difference" diff "$work/a" "$work/a"
same "summary" summary "$work/a"
same "show" show "$work/b" opal
same "a bad file" summary test.sh

# --- the real device
need_device
./collect.sh >"$work/device"
same "summary of the device" summary "$work/device"; head -5 "$work/py"
expect "most services are in system_server" "^ *1?[2-9][0-9][0-9] system_server" "$(head -1 "$work/py")"
expect "surfaceflinger has two names" "^ *2 /system/bin/surfaceflinger" "$(cat "$work/py")"
same "one service of the device" show "$work/device" "IPowerManager|"
expect "its SELinux type" "type +power_service" "$(cat "$work/py")"
finish
