# 03-notice: the licenses of what is in the images

The build of Android collects the license texts of every installed file in
`/<partition>/etc/NOTICE.xml.gz`; the Settings application shows them to the user. `notice.py` and
`notice.sh` read these files on this machine, and classify the texts.

    adb exec-out cat /system/etc/NOTICE.xml.gz > system.xml.gz
    ./notice.py system.xml.gz                  # number of files for each license
    ./notice.py -l GPL-2.0 system.xml.gz       # which files, because of which component
    make check                                 # both programs, on the running device

Expected result: `6 passed, 0 failed`. The counts are the start of a review: a file that cites a license may
only repeat the notices of a tool or of an unused part.
