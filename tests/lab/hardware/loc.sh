#!/system/bin/sh
# loc.sh - test a mock location provider and a synchronized vibration with cmd location and vibrator_manager
appops get com.android.shell android:mock_location
appops set com.android.shell android:mock_location allow
su shell cmd location providers add-test-provider opal --supportsAltitude; echo add=$?
su shell cmd location providers set-test-provider-enabled opal true
su shell cmd location providers set-test-provider-location opal --location 48.8584,2.2945 --accuracy 8; echo set=$?
dumpsys location | grep -A8 "opal provider:" | cut -c1-200
su shell cmd location providers remove-test-provider opal
appops set com.android.shell android:mock_location default
dumpsys location | grep -c "opal provider"
appops get com.android.shell android:mock_location
cmd vibrator_manager list
cmd vibrator_manager synced oneshot 100
sleep 0.3
dumpsys vibrator_manager | grep -iE "shell" | tail -3 | cut -c1-300
