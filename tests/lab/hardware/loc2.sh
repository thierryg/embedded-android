#!/system/bin/sh
# loc2.sh - add a mock location provider and read its state and event log in dumpsys location
appops set com.android.shell android:mock_location allow
su shell cmd location providers add-test-provider opal --supportsAltitude
su shell cmd location providers set-test-provider-enabled opal true
su shell cmd location providers set-test-provider-location opal --location 48.8584,2.2945 --accuracy 8
dumpsys location | grep -A10 "opal" | head -40 | cut -c1-200
echo ----
su shell cmd location providers remove-test-provider opal
appops set com.android.shell android:mock_location default
dumpsys location | sed -n "/Event Log/,\$p" | grep -v "gps\|fused" | tail -12
