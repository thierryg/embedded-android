# 05-manifest: read a repo manifest, fetch one directory without repo

An Android tree is about a thousand git repositories. The *manifest* says which ones, where they
go, and at which commit. `manifest.py` and `manifest.sh` (same options, same output) read it.

    ./manifest.py summary sample.xml                    # number of projects, directories, groups
    ./manifest.py find sample.xml frameworks/base/core  # project, revision, URL of a path
    ./manifest.py diff old.xml new.xml                  # what changed between two builds
    ./manifest.py get $AA_WORK/cvd/manifest.xml system/core/init /tmp/init
    make check

`get` downloads one directory, at the exact commit of the manifest, as an archive made by the
gitiles server: a few seconds instead of a checkout of 250 GB. This is how the sources quoted in
the book were obtained.

`sample.xml` holds 30 real projects. The complete manifest of the running device is
`$AA_WORK/cvd/manifest.xml` (from `../cuttlefish/cvd.sh fetch`). The bash version reads the XML
line by line and accepts only one element per line, which is how AOSP writes these files.
