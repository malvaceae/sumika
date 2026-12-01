#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

scripts/build-app.sh release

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
hdiutil create -quiet -ov -volname Sumika -srcfolder "$STAGING" -format UDZO "$DMG"
rm -rf "$STAGING"
echo "$DMG"
