# 25-memhog - what the numbers of memory mean, and a safe place to use too much of it

- `memhog lesson` maps, writes, shares, compresses and frees 32 MB, and prints RSS, PSS and USS
  after each step.
- `memhog eat MB` uses memory until it is killed. **Do not run it alone on a device that you
  share**: use `cage.sh`, which creates a cgroup with a limit, so that only this program suffers.

      make check
      adb shell su root sh /data/local/tmp/cage.sh 64M max /data/local/tmp/memhog eat 128
      adb shell su root sh /data/local/tmp/cage.sh 64M 0 /data/local/tmp/memhog eat 128
