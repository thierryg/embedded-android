# 04-apk: read an APK without the SDK

`apk.py` and `apk.sh` read the three layers of a package, with the same output:

    ./apk.py zip FILE         the entries of the ZIP archive and the offsets of their data
    ./apk.py sign FILE        the APK signing block: schemes, algorithms, certificate; the
                              digest of the content is computed again and compared
    ./apk.py manifest FILE    AndroidManifest.xml, decoded from binary XML

They check the digest, which detects a damaged file, not the signature of this digest: for a
decision of trust, use `apksigner verify`. A manifest with namespaces other than `android:` is not
handled.

    make            # copies the package of ../04-app
    make check      # compares both programs with aapt2, damages the package, tries to install it

Expected result: `8 passed, 0 failed` (without a device, the last test is skipped). The bash version
reads the file with `od`, one number at a time: it is for small packages.
