# 16-bionic: the C library and the dynamic linker of Android

| File | What it shows |
|---|---|
| `namespaces.c` | which libraries a program may load, according to its directory |
| `libc.c` | the same source with bionic, glibc and musl, on the same device |
| `mistakes.c` | double free, overflows, wrong `close()`: the answers of Scudo, FORTIFY and fdsan |
| `elfalign.py`, `elfalign.sh` | can an ELF file run on a kernel with 16 KB pages? |
| `hello.c` | the size of a static program |

    make && make check        # on the virtual device of ../cuttlefish/cvd.sh
    make musl                 # the third C library, with the package musl-tools
    ./elfalign.sh bin/*       # or elfalign.py: the output is the same

The test copies `namespaces` into the directories that `ld.config.txt` associates with each
section: `/data/local/tests/vendor` gives a program the libraries of a vendor process. These
directories are created by init and belong to the user `shell`.

Expected result: `11 passed`.
