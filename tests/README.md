# Tests

Everything that was used to check the book on a real Android system is in the repository, at three levels.

| Where | Content | How to run it |
|---|---|---|
| `examples/*/test.sh` | the test of each example, maintained with it | `make -C examples/18-raw-binder check` |
| `examples/*/test-*.sh`, `check-*.sh`, `*-cycle.sh`... | longer tests, which restart or modify a second virtual device | the script itself, or `tests/run.sh --slow` |
| `tests/lab/` | the experiments behind the outputs and the numbers of the book | see [lab/README.md](lab/README.md) |

## Run them

    examples/cuttlefish/cvd.sh fetch     # once: images of the virtual device, 2.2 GB
    examples/cuttlefish/cvd.sh start
    tests/run.sh                         # all the examples, with a summary
    tests/run.sh -j 3 16 17 18           # three at a time, only these
    tests/run.sh --slow 41b              # with the tests that need the second device
    tests/run.sh --only-slow             # only these, for all the examples: about one hour

[RESULTS.md](RESULTS.md) contains the results of the last complete run.

`tests/run.sh` prints one line for each test and keeps the complete output in `$AA_WORK/test-logs`. A test that
needs a device prints SKIP when there is none. The tests of the second device wait for each other with a lock
(`$AA_WORK/cvd2.lock`), so that two of them never restart the same device. Do not run other tests at the same time as
an example that measures durations: the numbers would be wrong, even if the test passes.

## Docker

| File | Role |
|---|---|
| [`examples/Dockerfile`](../examples/Dockerfile) | the image `android-lab`: Cuttlefish and all the tools of the examples |
| [`examples/container.sh`](../examples/container.sh) | runs a compiler or a tool in this image, without network |
| [`examples/cuttlefish/cvd.sh`](../examples/cuttlefish/cvd.sh) | builds the image, and runs the virtual devices in it |
| [`tests/lab/docker/Dockerfile.first`](lab/docker/Dockerfile.first) | the first version of the image, on which the first device of the book was started |

    docker build -t android-lab - < examples/Dockerfile     # cvd.sh does it when the image is missing
