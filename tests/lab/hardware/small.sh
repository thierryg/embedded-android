#!/system/bin/sh
# small.sh - list the dumps and commands of context hub, vibrator, lights, infrared and power
echo "== hub"; service list | grep -iE "contexthub|motion|gnss|ISensors|dynamic" | cut -c1-150
dumpsys contexthub | head -60 | cut -c1-160
echo "== vib"; cmd vibrator_manager help | head -60
dumpsys vibrator_manager | head -50 | cut -c1-160
echo "== lights"; dumpsys lights | head -20; cmd lights help 2>&1 | head
echo "== ir"; dumpsys consumer_ir | head; cmd package list features | grep -iE "sensor|location|consumerir|usb|contexthub"
echo "== power"; ls -l /dev/hvc* | grep -c hvc
