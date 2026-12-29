# 04-screen: a screen, as an application sees it

`screen.py` and `screen.sh` take the two values that `wm size` and `wm density` print, and give what the
application receives: the size in density-independent pixels, the directory of its images, the window
size class, and the name of the size used before Android 3.2.

    ./screen.py 1080x2400 420
    make check              # compares both programs on 19 screens, and tests the limits

The rules come from the source of Android 17; the header of `screen.py` names the files. The programs
suppose that the application fills the screen: in a window, give the size of the window.

Expected result: `27 passed, 0 failed`. No device is needed.
