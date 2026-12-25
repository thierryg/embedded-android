#!/system/bin/sh
# l7.sh - remove the empty data_mirror directories of the leftover volume
U=d38f39d6-aff9-4718-a6a9-33ffd79aa600
for d in data_ce data_de misc_ce misc_de; do nsenter -t 1 -m -- rmdir /data_mirror/$d/$U; done
ls /data_mirror/data_ce /data_mirror/misc_de; rm -f /data/local/tmp/tryF.sh
