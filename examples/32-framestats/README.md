# 32-framestats: where the time of a frame goes

`dumpsys gfxinfo PACKAGE framestats` prints about twenty timestamps for each of the last 120
frames. `framestats.py` and `framestats.sh` (same output) compute the duration of the phases:

    adb shell dumpsys gfxinfo com.android.settings framestats | ./framestats.py
    make check

    phase                      median     90 %      max
    wait for the UI thread        6.4     26.8     46.3
    ...
    TOTAL                        71.9    163.9    203.9
    38 frames, 37 after their deadline

The values above are those of a virtual device that draws with its processor (SwiftShader): on it,
only the first lines, which are the work of the application, mean something.
