#!/system/bin/sh
# scoped.sh - see the shared storage as an application sees it.
#
#   scoped.sh [PACKAGE]     run as root; the default package is com.android.dialer
#
# MediaProvider decides by the user id of the caller. The script takes the user id of an
# application that has no storage permission (su UID,GID,9997: 9997 is the group "everybody"),
# and tries the usual accesses on files that belong to another owner, the user shell.
PACKAGE=${1:-com.android.dialer}
APP=$(pm list packages -U "$PACKAGE" | sed -n "s/^package:$PACKAGE uid://p")
[ -n "$APP" ] || { echo "scoped.sh: no package $PACKAGE" >&2; exit 1; }
D=/sdcard/Download
OTHER=/sdcard/Android/data/org.example.other

# Run a command as the application, and print the command with the first line of its result.
# [snippet:app]
app() {
    local result
    result=$(su "$APP,$APP,9997" sh -c "$1" 2>&1 | head -n 1)
    printf '%-44s %s\n' "$1" "${result:-ok, no output}"
}
# [/snippet]

su shell sh -c "echo secret > $D/report.pdf"
mkdir -p $OTHER

# [snippet:try]
app "ls $D"                             # the files of the others are not listed
app "cat $D/report.pdf"                 # and cannot be read
app "echo mine > $D/mine.txt"           # a new file: no permission is needed
app "ls $D"
app "cat $D/mine.txt"
app "echo x > /sdcard/top.txt"          # not in a collection
app "echo x > /sdcard/Pictures/a.txt"   # wrong type for this collection
app "ls $OTHER"                         # the directory of another application
# [/snippet]

app "rm $D/mine.txt"
su shell rm $D/report.pdf
rmdir $OTHER
