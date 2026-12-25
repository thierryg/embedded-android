#!/system/bin/sh
# sd.sh - list the UIDs that write most according to storaged, and count volume records
dumpsys storaged | awk 'NF==9 {w[$1]+=$3+$5+$7+$9} END {for (u in w) print w[u], u}' | sort -rn | head -4
dumpsys storaged | awk 'NF==2 || /,/' | head -3
dumpsys mount | grep -c VolumeRecord
