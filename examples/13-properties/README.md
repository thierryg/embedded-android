# 13-properties: read and watch the system properties

- `propdump.c` maps the files of `/dev/__properties__` and walks the trie that init maintains there,
  without any help from libc. One file per SELinux type: run it as root to see them all.
- `propwatch.c` prints every change of a property for a given time, with the functions of libc. It
  sleeps on a futex; it does not poll.

      adb shell /data/local/tmp/propwatch 10       # then change something in the settings

`make check` compares `propdump` with `getprop`. Expected: `13-properties: 6 passed, 0 failed`.
