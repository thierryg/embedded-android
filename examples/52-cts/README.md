# 52-cts: run a part of the CTS, and read a report

| File | What it does |
|---|---|
| `zipget.py`, `zipget.sh` | extract some files of a zip archive that stays on its server |
| `cts.sh` | fetches the harness and some modules, and runs them on the virtual device |
| `report.py`, `report.sh` | read `test_result.xml`, apply a list of waivers, decide |
| `data/test_result.xml` | a real report: one good module, one with three failures, one that did not start |
| `data/waivers.txt` | a list of waivers: valid, expired, useless |

    ./cts.sh fetch                             # once: 470 MB instead of 30 GB
    ./cts.sh list Binder                       # the modules that contain this word
    ./cts.sh get CtsNdkBinderTestCases
    ./cts.sh run CtsNdkBinderTestCases
    ./cts.sh console list results              # the sessions, with their numbers
    ./cts.sh retry 3                           # only what failed or did not run in session 3
    ./report.py -w data/waivers.txt data/test_result.xml
    make check

Some modules reboot the device, or change it (`CtsKernelConfigTestCases` asks for a reboot before it
starts): `cts.sh run` uses `--disable-reboot`. The harness downloads a public configuration from Google;
its statistics are disabled with `DISABLE_CLEARCUT=1`.

Expected result: `13 passed` (`11 passed` without the CTS).
