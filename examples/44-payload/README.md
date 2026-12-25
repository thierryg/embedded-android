# 44-payload: inside payload.bin

`payload.py` and `payload.sh` read the payload of an A/B update without any library: the header,
the manifest (a protobuf message, decoded by hand), and the operations. Both have the same options
and the same output; the version in bash needs `xxd`, `xz`, `bzip2` and `awk`.

    ./payload.py info  samples/full.bin                    # header, conditions, partitions, statistics
    ./payload.py ops   samples/incremental.bin opal        # the operations of one partition
    ./payload.py apply samples/full.bin opal /tmp/new.img
    ./payload.py diff  old.img new.img                     # equal, moved, zero and new blocks

FILE is a `payload.bin`, or the package that contains it. `apply` verifies the SHA-256 of each
operation and of the result. It does not execute the binary patches (`BROTLI_BSDIFF`, `PUFFDIFF`,
`ZUCCHINI`, `LZ4DIFF`): use `ota_extractor` of the build for these.

| File              | What it is                                                              |
|:------------------|:------------------------------------------------------------------------|
| `images.sh`       | makes small images for the tests, with known differences                |
| `make-samples.sh` | makes `samples/` with `delta_generator`: only to change them            |
| `samples/`        | small payloads, so that `make check` needs no download                  |

    make check        # both versions, on the samples; the packages of 44-ota too, if they exist
