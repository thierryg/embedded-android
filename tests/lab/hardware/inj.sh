#!/system/bin/sh
# inj.sh - inject motion and rotation into the virtual sensors and read the values back
settings put system accelerometer_rotation 0
sleep 1
dumpsys sensorservice | sed -n 2,5p
/vendor/bin/cuttlefish_sensor_injection motion 1 2 9 20 0 -40 0 0 0; echo inject=$?
(cd /data/local/tmp; ./sensors -t 1 -r 50 -n 100 -v | uniq -c -f 2 ) & 
sleep 1
/vendor/bin/cuttlefish_sensor_injection rotate 30; echo rotate=$?
wait
sleep 1
/vendor/bin/cuttlefish_sensor_injection rotate 0; echo rotate=$?
cd /data/local/tmp; ./sensors -t 1 -n 3 -v
settings put system accelerometer_rotation 1
sleep 1
dumpsys sensorservice | sed -n 2,5p
