#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

scripts/build-app.sh release

APP="build.noindex/Sumika.app"
VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")
OUT="build.noindex/distribution"
STAGING="$OUT/dmg-root"
DMG="$OUT/sumika-v$VERSION.dmg"

rm -rf "$STAGING"
mkdir -p "$STAGING"
ditto "$APP" "$STAGING/Sumika.app"
ln -s /Applications "$STAGING/Applications"
hdiutil create -quiet -ov -volname Sumika -srcfolder "$STAGING" -format UDZO "$DMG"
rm -rf "$STAGING"
echo "$DMG"
