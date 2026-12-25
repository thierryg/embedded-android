#!/system/bin/sh
# 21b-dialer-start.sh - device, root: cold starts of the Dialer, three filters, rotating order; lines ROUND FILTER STATUS WALL_MS CPU_TICKS
# start.sh - cold start of the dialer with each compiler filter, interleaved: ROUND FILTER WALL_MS CPU_TICKS
p=com.android.dialer
one() { am force-stop $p; sleep 1; w=$(am start -W -n $p/.main.impl.MainActivity | grep TotalTime | tr -dc 0-9); sleep 2; pid=$(pidof $p); set -- $(sed 's/.*) //' /proc/$pid/stat); echo "$w $((${12} + ${13}))"; }
r=1
while [ $r -le 8 ]; do
  case $((r % 3)) in 1) o="verify speed-profile speed";; 2) o="speed verify speed-profile";; 0) o="speed-profile speed verify";; esac
  for f in $o; do
    pm compile -m $f -f $p >/dev/null; st=$(pm art dump $p | grep -o "status=[a-z-]*"); one >/dev/null
    echo "$r $f $st $(one)"; echo "$r $f $st $(one)"
  done
  r=$((r + 1))
done
