#!/bin/bash
# wait for memory, then run the boot test once
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $REPO/examples/09-images
for i in $(seq 200); do
  a=$(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo)
  if [ "$a" -gt 5500 ] && ! docker inspect -f x "$(docker ps --format '{{.Names}}' | grep '2$' | head -1)" >/dev/null 2>&1; then break; fi
  sleep 10
done
[ "$a" -gt 5500 ] || { echo "no memory: $a MB"; exit 3; }
echo "available $a MB"; exec timeout 540 ./test-boot.sh
