# 04-app: a complete application, driven from the shell

One package with the four kinds of components. Each callback writes a line in a journal, and the
journal is the content provider of the application: `content query` reads it from the shell.

| File | Component |
|------|-----------|
| `MainActivity.java` | activity, with its state saved in a `Bundle` |
| `SumService.java` | started service, in a second process (`android:process=":worker"`) |
| `PokeReceiver.java` | broadcast receiver of the manifest |
| `JournalProvider.java` | content provider on SQLite, closed to other applications by a permission |
| `JournalApplication.java` | the object of the process |

Run:

    make            # bin/journal.apk, without Gradle (see ../app.mk)
    make check      # install, start, change the language, kill, restart, uninstall

By hand:

    adb shell am start -W -n org.example.journal/.MainActivity --ei count 5
    adb shell content query --uri content://org.example.journal/events
    adb shell dumpsys package org.example.journal

Expected result: `8 passed, 0 failed`. The journal shows the order of the callbacks and the numbers
of the processes, before and after the death of the first one.
