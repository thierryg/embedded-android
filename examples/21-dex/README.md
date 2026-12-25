# 21-dex: read a DEX file, and the headers of the other files of ART

`dexread.py` and `dexread.sh` decode the header, the map, the strings, the methods and the
classes of a DEX file, with no library. They take a `.dex`, or a `.jar` or `.apk` that contains one.
`artfile.py` and `artfile.sh` recognize the other files of ART and print their headers: `.vdex`,
`.odex` and `.oat` (an ELF file with an OAT header inside), `.art` (image of a heap), `.prof`.

    make check                                # builds sample.apk from src/, compares with dexdump
    ./dexread.py -f -l bin/sample.apk
    ./dexread.py -c bin/sample.apk            # classes, methods, registers, size of the code
    ./dexread.py /path/to/framework.jar       # version 041: several DEX in one container
    adb pull /system/framework/oat/x86_64/services.odex
    ./artfile.py services.odex                # version, instruction set, compiler filter...

The Python and the bash versions have the same options and print the same text. The shell needs
30 seconds for the 4200 methods of `am.jar`: use Python for the large files. The test compares the
results with `dexdump`, `oatdump` and `profman`, follows the checksum of `services.jar` from file to
file, modifies one byte to show that the checksum and the signature detect it, and runs the sample
with `app_process`.
