#!/bin/bash
# sy.sh - print the options of the device sync and umount commands
sync --help
umount --help | grep -i -E "loop|-D"
