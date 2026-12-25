# 31-kiosk: a device with one application

An application that is at the same time the *device owner* (`Admin.java`: policies), and the home
screen (`KioskActivity.java`: it starts lock task mode).

    make check                            the application alone, on the first virtual device
    make -C ../31-product check-product   the kiosk, on the second one

By hand, on a device that you can erase:

    adb install -t bin/opalkiosk.apk
    adb shell dpm set-device-owner org.example.opal.kiosk/.Admin
    adb shell input keyevent HOME
    adb shell am start -a android.settings.SETTINGS        # Error: Activity not started
    adb shell dpm remove-active-admin org.example.opal.kiosk/.Admin

The last command works only because the manifest says `testOnly="true"`. A product removes this
attribute; then only the application itself, or a factory reset, can end the ownership.
`set-device-owner` is refused when the device already has an account.
