# 42-avb: Verified Boot by hand

| File                | What it does                                                                  |
|:--------------------|:------------------------------------------------------------------------------|
| `avb-lab.sh`        | keys, signatures, a chained partition, damaged bytes, a wrong key             |
| `vbmeta-digest.py`  | computes from the images the digest that the device reports and certifies      |
| `vbmeta-digest.sh`  | the same in bash                                                              |
| `verity.sh`         | second device: damages a partition; what dm-verity and the bootloader do      |
| `aosp/`             | the variables of `BoardConfig.mk` for a product with its own keys             |

    make lab                                # everything in $AA_WORK/cvd/avb-lab
    ./vbmeta-digest.py $AA_WORK/cvd
    make check                              # about 20 seconds
    ./verity.sh                             # about 3 minutes, restarts the second virtual device

`avbtool` is the one of `../cuttlefish` (host tools of the virtual device). The keys of the laboratory
are created without a password, to be thrown away. `aosp/` was not compiled in a complete build.
