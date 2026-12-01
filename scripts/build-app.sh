#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
. scripts/require-xcode.sh

if [ "${1:-}" = "release" ]; then
    set -- -c release --arch arm64 --arch x86_64
else
    set -- -c debug
fi
swift build "$@" --product Sumika
BIN=$(swift build "$@" --show-bin-path)

APP="build.noindex/Sumika.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/Sumika" "$APP/Contents/MacOS/Sumika"
cp packaging/Info.plist "$APP/Contents/Info.plist"
cp packaging/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --options runtime --sign - "$APP"
echo "$APP"
