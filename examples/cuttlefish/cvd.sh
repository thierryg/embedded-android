#!/bin/bash
# cvd.sh - run a real Android (Cuttlefish, the virtual device of AOSP) in a container.
#
# Usage: cvd.sh fetch            download the images and the host tools (2.2 GB, unpacked 4 GB)
#        cvd.sh start [OPTION]   boot, and wait for the end of the boot; options go to launch_cvd
#        cvd.sh adb ARGS...      run adb, for example: cvd.sh adb logcat -d
#        cvd.sh fastboot ARGS... the same with fastboot, after: cvd.sh adb reboot bootloader
#        cvd.sh sh COMMAND       run a command as root in Android
#        cvd.sh host COMMAND     run a tool of the host package (avbtool, lpmake, aapt2...)
#        cvd.sh log [NAME]      print a log of the device: kernel (default), logcat, launcher
#        cvd.sh status | stop
#
# Nothing is installed on this machine and no program runs as root on it. The container
# only receives KVM, the vsock and tun devices, and the right to configure its own network.
# Environment: AA_WORK, CF_BUILD (see ../env.sh), CVD_CPUS (4), CVD_MEM in MB (4096),
# CVD_NUM (1; 2 is a second device).
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$here/../env.sh"
dir=$AA_WORK/cvd
# CVD_NUM=2 starts and addresses a second, independent device: for tests that reboot it.
num=${CVD_NUM:-1}
[ "$num" = 1 ] || AA_CVD=$AA_CVD$num
serial=127.0.0.1:$((6519 + num))
die() { echo "cvd.sh: $*" >&2; exit 1; }
running() { [ "$(docker inspect -f '{{.State.Running}}' "$AA_CVD" 2>/dev/null)" = true ]; }
inside() { docker exec -u "$(id -u)" -e HOME="$dir" -w "$dir" "$AA_CVD" "$@"; }
adb() {
    [ "$(inside bin/adb -s $serial get-state 2>/dev/null)" = device ] ||
        inside bin/adb connect $serial >/dev/null
    inside bin/adb -s $serial "$@"
}

fetch() {
    local url=https://ci.android.com/builds/submitted/$CF_BUILD/$CF_TARGET/latest/raw
    mkdir -p "$dir"
    [ -L "$dir/bin/launch_cvd" ] || curl -fL "$url/cvd-host_package.tar.gz" | tar -xz -C "$dir"
    [ -f "$dir/super.img" ] || {
        curl -fL -o "$dir/img.zip" "$url/${CF_TARGET%-*}-img-$CF_BUILD.zip"
        (cd "$dir" && unzip -q -o img.zip && rm img.zip)
    }
    [ -f "$dir/manifest.xml" ] || curl -fL -o "$dir/manifest.xml" "$url/manifest_$CF_BUILD.xml"
    echo "Android build $CF_BUILD is in $dir"
}

start() {
    running && { echo "already running"; return; }
    [ -L "$dir/bin/launch_cvd" ] || die "no Android images in $dir: run '$0 fetch' first"
    [ -w /dev/kvm ] || die "/dev/kvm is missing, or you are not in the group kvm"
    docker image inspect "$AA_IMAGE" >/dev/null 2>&1 ||
        docker build -t "$AA_IMAGE" - < "$here/../Dockerfile"
    docker rm -f "$AA_CVD" >/dev/null 2>&1 || true
    # The proxy of fastboot listens on an IPv6 socket, and docker disables IPv6 in its containers.
    local ipv6=()
    [ ! -d /proc/sys/net/ipv6 ] ||
        ipv6=(--sysctl net.ipv6.conf.all.disable_ipv6=0 --sysctl net.ipv6.conf.default.disable_ipv6=0)
    docker run -d --name "$AA_CVD" --init --hostname cvd \
        --device /dev/kvm --device /dev/vhost-vsock --device /dev/vhost-net --device /dev/net/tun \
        --cap-add NET_ADMIN --sysctl net.ipv4.ip_forward=1 "${ipv6[@]}" --shm-size 2g \
        --group-add "$(stat -c %g /dev/kvm)" -v "$dir:$dir" "$AA_IMAGE" sleep infinity >/dev/null
    # Bridges and taps of the virtual device, in the network namespace of the container.
    docker exec "$AA_CVD" sh -c 'groupadd -g '"$(stat -c %g /dev/kvm)"' kvm; useradd -o -u '"$(id -u)"' -d '"$dir"' cvd 2>/dev/null
        /etc/init.d/cuttlefish-host-resources start 2>&1; usermod -aG cvdnetwork,kvm cvd' >"$dir/net$num.log" 2>&1 || true
    # launch_cvd examines its parent process, so it needs a shell between it and docker.
    # launch_cvd wants room for a full /data (8 GB) in the container, even if the file stays small
    local room
    room=$(docker exec "$AA_CVD" df --output=avail -k /var/tmp | tail -1)
    if [ "$room" -lt 8400000 ]; then
        docker rm -f "$AA_CVD" >/dev/null
        die "not enough room for the images: $((room / 1000000)) GB free on the disk of Docker, 8.6 GB needed"
    fi
    docker exec -u cvd -e HOME="$dir" -w "$dir" "$AA_CVD" sh -c 'bin/launch_cvd "$@"; exit $?' sh --daemon \
        --cpus="${CVD_CPUS:-4}" --memory_mb="${CVD_MEM:-4096}" --gpu_mode=guest_swiftshader \
        --base_instance_num="$num" --start_webrtc=false --enable_sandbox=false --report_anonymous_usage_stats=n \
        --guest_enforce_security=true "$@" >"$dir/launch$num.log" 2>&1 ||
        { tail -20 "$dir/launch$num.log" >&2; docker rm -f "$AA_CVD" >/dev/null; die "launch_cvd failed, see $dir/launch$num.log"; }
    until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do sleep 1; done
    echo "Android $(adb shell getprop ro.build.version.release_or_codename), $(adb shell getprop ro.build.id), is ready"
}

case ${1:-} in
fetch)  fetch ;;
start)  shift; start "$@" ;;
adb)    shift; adb "$@" ;;
fastboot) shift; inside bin/fastboot -s "tcp:$serial" "$@" ;;
sh)     shift; adb shell su root sh -c "'$(printf '%s' "$*" | sed "s/'/'\\\\''/g")'" ;;
host)   shift; docker run --rm -u "$(id -u)" -v "$dir:$dir" -w "$dir" "$AA_IMAGE" sh -c 'PATH=$PWD/bin:$PATH; "$@"' sh "$@" ;;
status) running && adb shell getprop sys.boot_completed ;;
stop)   docker rm -f "$AA_CVD" ;;
log)    inside sh -c 'cat cuttlefish_runtime."$2"/logs/"$1"*' sh "${2:-kernel}" "$num" ;;
*)      sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
