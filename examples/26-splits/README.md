# 26-splits - one application in several files, and what the system refuses

`make` builds the same application twice: `bin/splits.apk`, a single file, and `bin/split/`, a base
with the code and one file for each language, as a store delivers it (`split.sh`). `session.sh`
installs the parts in one session of the package installer.

    make check
    adb push bin/split/base.apk bin/split/fr.apk session.sh /data/local/tmp/
    adb shell sh /data/local/tmp/session.sh /data/local/tmp/base.apk /data/local/tmp/fr.apk
    adb shell content call --uri content://org.example.splits --method fr

`old.apk` (lower version) and `other.apk` (another key) are there to see the errors. `adb
install-multiple FILE...` does the work of `session.sh` from the PC.
