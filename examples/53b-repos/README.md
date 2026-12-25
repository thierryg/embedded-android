# 53b-repos: list, count, and compare the repositories of Android

`android.googlesource.com` has more than 3000 public repositories, and the manifest of the platform
uses about a third of them. `repos.py` and `repos.sh` (same options, same output) say which ones.

    ./repos.py fetch server server.txt                                     # names on the server
    ./repos.py fetch platform/manifest:android-latest-release latest.xml   # a manifest
    ./repos.py groups latest.xml            # number of repositories by directory
    ./repos.py only server.txt latest.xml   # what the platform does not use
    ./repos.py compare old.xml new.xml      # added and removed repositories, by directory
    ./repos.py cover server.txt latest.xml kernel.xml    # what each manifest adds
    make check                              # works without a device; the download is optional

A file is either a manifest or a list of names: the first character (`<`) makes the difference.

`appendix` writes an appendix of the book, the complete list of the repositories, from
`template.md` (the text) and `groups.txt` (one sentence by group, and the order of the groups):

    ./repos.py appendix latest.xml server.txt template.md groups.txt > ../../book/chapters/92-aosp-repositories.md

`sample/` holds a few real lines of the platform manifest, of the manifest of the kernel branch
`common-android17-6.18`, and of the list of the server (December 2026). Expected result of
`make check`: all the lines `ok`, and two versions that never differ.

The server limits the number of requests by address. Two or three downloads are fine; a loop on
all the repositories is not.
