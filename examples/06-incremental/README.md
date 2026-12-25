# 06-incremental: what runs again when something changes

A build system in miniature with the stages of the build of Android: an *analysis* that reads a
blueprint file (`tree/mini.bp`) and writes a graph of steps (`out/build.ninja`), then an
*executor* (Ninja) that runs the steps that are out of date.

| File | Contents |
|---|---|
| `minisoong.py`, `minisoong.sh` | the same program in Python and in bash |
| `rules.ninja` | the four kinds of steps: compile, link a library, table of contents, link a program |
| `tree/` | a library and a program in C, described by `mini.bp` |
| `test.sh` | changes one thing at a time and compares the steps that run |

    cp -r tree /tmp/t
    ./minisoong.py /tmp/t            # 5 steps
    ./minisoong.py /tmp/t            # no work to do
    touch /tmp/t/lib/new.c
    ./minisoong.py /tmp/t            # the glob gives another list: analysis, then 4 steps
    ninja -C /tmp/t -f out/build.ninja -d explain

What it takes from Soong: the analysis records the files, the environment variables and the globs
that it has read, and runs again only if one of them changes; the step `toc` writes the table of
contents of a shared library only when it is different (`restat = 1`), so that the programs that
use the library are not linked again when only the body of a function changes. What it does not
have: mutators and variants, a sandbox, a cache of the analysis per module, and the packaging.

`NINJA="/path/to/siso ninja" ./minisoong.py /tmp/t` runs the graph with Siso, the executor of AOSP
(`prebuilts/siso/linux-x86/siso` in the tree).

It needs `ninja`, `gcc`, and `readelf` on this machine, and no Android device. The test takes two
seconds. Tested: 22 checks passed.
