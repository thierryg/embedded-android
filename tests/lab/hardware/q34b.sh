#!/system/bin/sh
# q34b.sh - print the dumps of media resource manager, extractor and codec metrics
dumpsys media.resource_manager | head -60 | sed 's/^/ /'
dumpsys media.extractor | head -20
dumpsys media.metrics | grep -E 'codec' | tail -4 | cut -c1-900
