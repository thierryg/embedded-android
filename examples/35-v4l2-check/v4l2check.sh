#!/system/bin/sh
# v4l2check.sh [-v] [DEVICE] [WIDTH HEIGHT FOURCC [FPS]] - qualify a V4L2 camera before the HAL.
#
# Run it on the device as root. It checks what a camera HAL needs from the driver: the capture
# capability, the format, the rate, frames without a hole in their numbers, and timestamps on
# the monotonic clock. The exit status is the number of failed checks.
#
#   -v   load vivid, the virtual camera of the kernel, use it, and unload it at the end
#
# Default: /dev/video0 640 360 NV12 25
vivid=
[ "$1" = -v ] && { vivid=1; shift; }
log=/data/local/tmp/v4l2check.log
trap 'rm -f $log; [ -z "$vivid" ] || rmmod vivid' EXIT
failed=0
check() { # check TEXT CONDITION...: run the condition, print the result
    text=$1; shift
    if "$@"; then echo "ok    $text"; else echo "FAIL  $text"; failed=$((failed + 1)); fi
}

if [ -n "$vivid" ]; then
    insmod /vendor_dlkm/lib/modules/vivid.ko node_types=1 || exit 9   # 1: only a capture node
    sleep 1
    dev=/dev/$(cd /sys/class/video4linux && grep -l vivid */name | head -1 | cut -d/ -f1)
else
    dev=${1:-/dev/video0}
    [ $# -gt 0 ] && shift
fi
w=${1:-640} h=${2:-360} fourcc=${3:-NV12} fps=${4:-25}
echo "$dev: $(v4l2-ctl -d $dev --info | sed -n 's/.*Card type *: //p'), $w x $h $fourcc, $fps/s"

check "capture and streaming" test "$(v4l2-ctl -d $dev --info |
    sed -n '/Device Caps/,$p' | grep -cE '^[[:space:]]+(Video Capture|Streaming)')" -ge 2
v4l2-ctl -d $dev --set-fmt-video=width=$w,height=$h,pixelformat=$fourcc \
    --set-parm=$fps >/dev/null 2>&1
got=$(v4l2-ctl -d $dev --get-fmt-video | awk '/Width/ {s=$3} /Pixel/ {gsub("\x27", "", $4); f=$4} END {print s, f}')
check "format: $got" test "$got" = "$w/$h $fourcc"

v4l2-ctl -d $dev --stream-mmap=4 --stream-count=$((fps * 2)) --verbose >$log 2>&1
# "cap dqbuf: 1 seq: 5 bytesused: 345600 ts: 6151.72 delta: 40.000 ms (ts-monotonic, ...)"
set -- $(awk -v fps=$fps '/dqbuf/ {
        for (i = 1; i < NF; i++) { if ($i == "seq:") q = $(i+1); if ($i == "ts:") t = $(i+1) }
        if (n++) { holes += q - last - 1; if (t <= before) back++ } else first = t
        last = q; before = t; if (/ts-monotonic/) mono++ }
    END { r = (before > first) ? (n - 1) / (before - first) : 0
        printf "%d %d %d %d %.2f %d", n, holes, back, mono, r, (r > fps * 0.95 && r < fps * 1.05) }' $log)
check "$1 frames, rate $5/s" test "$6" = 1
check "no frame lost by the driver" test "$2" = 0
check "timestamps grow, monotonic clock" test "$3 $4" = "0 $1"
exit $failed
