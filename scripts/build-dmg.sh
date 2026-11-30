#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

"$(dirname "$0")/build-app.sh" release

APP="build/Sumika.app"
VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")
BUILD=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Contents/Info.plist")
OUT="build/distribution"
STAGING="$OUT/dmg-root"
DMG="$OUT/Sumika-$VERSION-$BUILD.dmg"

rm -rf "$STAGING"
mkdir -p "$STAGING"
ditto "$APP" "$STAGING/Sumika.app"
ln -s /Applications "$STAGING/Applications"
rm -f "$DMG"
diskutil image create from --format UDZO --volumeName "Sumika" "$STAGING" "$DMG" >/dev/null
rm -rf "$STAGING"
echo "$DMG"
