#!/system/bin/sh
# lat.sh - measure AAudio low latency and underruns twelve times, with the media.aaudio dump
cd /data/local/tmp
for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
    ./tone -m low -b 2 -t 1 > lat.out 2>&1 &
    sleep 0.7; dumpsys media.aaudio > lat.dump; wait
    echo "$i: $(grep -E '^latency|^underruns' lat.out | tr -s ' \n' ' ') || $(grep -iE 'xrun|MMAP: framesTransferred|HW: |mFramesTransferred|counter' lat.dump | tr -s ' \n' ' ' | cut -c1-250)"
done
[ -s lat.dump ] && cat lat.dump | head -60
rm -f lat.out lat.dump
