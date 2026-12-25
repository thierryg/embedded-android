#!/bin/bash
# get-old-source.sh - computer: fetch one file of AOSP at a tag
# get.sh PROJECT TAG PATH - one file of AOSP at an old tag, cached; prints the local name
S=${LAB:-$HOME/android-lab}/hist
f="$S/$2/$1/$3"; [ -s "$f" ] && { echo "$f"; exit 0; }
[ -e "$f.404" ] && exit 1
mkdir -p "$(dirname "$f")"
code=$(curl -sS --retry 2 -m 60 -o "$f.b64" -w '%{http_code}' "https://android.googlesource.com/platform/$1/+/refs/tags/$2/$3?format=TEXT")
if [ "$code" = 200 ]; then base64 -d "$f.b64" > "$f"; rm "$f.b64"; echo "$f"; else rm -f "$f.b64"; [ "$code" = 404 ] && touch "$f.404"; echo "$code $2 $3" >&2; exit 1; fi
