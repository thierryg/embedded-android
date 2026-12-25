# 04b-apk-inspect: the map of an APK, its signing block, its resources

`04-apk` lists the entries of a package, checks the digest of its content, and decodes its manifest.
This example reads what `04-apk` leaves out, in Python and in bash, with the same output:

    ./apkmap.py layout FILE          every byte of the archive in order, and the alignments
    ./apkmap.py block FILE           all the pairs of the APK signing block, all the signers
    ./apkmap.py xml FILE ENTRY       a binary XML file, chunk by chunk
    ./apkmap.py table FILE           resources.arsc: pools, packages, types, configurations
    ./apkmap.py values FILE [ID]     the resources, or one of them (0x7f010000), with the offsets
    ./apkmap.py idsig FILE           FILE.idsig, the signature v4, and its hash tree computed again

It decodes the signatures; it does not verify them. For a decision of trust, use `apksigner verify`.

    make                # builds bin/sample.apk, bin/hybrid.apk, bin/compact.apk
    make check          # compares the two programs, aapt2, and what Android accepts
    make check-bundle   # makes an App Bundle, derives the split APKs, installs them in stages

| File | Content |
|---|---|
| `sample/` | a small application with one resource of each kind |
| `make-samples.sh` | schemes v1 to v3.1 with a rotated key, v3.2 with an ML-DSA key, v4, a source stamp |
| `extra/`, `bundle.sh` | a feature module; the App Bundle is made with `aapt2`, `zip`, and `bundletool` |

`make-samples.sh` needs a recent `apksigner`: it takes that of the build of Android that the book uses, inside
`otatools.zip` (a few megabytes are transferred). `bundle.sh` downloads `bundletool` (32 MB). The ML-DSA
key needs OpenSSL 3.5, which the container has.

Expected results: `25 passed, 0 failed` for `make check`, `9 passed, 0 failed` for `make check-bundle`. Without
a device, the tests that install something are skipped. The bash version reads the file into an array of
numbers: it takes a fraction of a second for these samples, and is not made for packages of
several megabytes. The Python version reads the 788 000 values of the Settings application in five seconds.
