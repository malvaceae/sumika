#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
CONFIG="debug"
if [ "${1:-}" = "release" ]; then
    CONFIG="release"
fi
swift build -c "$CONFIG" --product Sumika
APP="build/Sumika.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp ".build/$CONFIG/Sumika" "$APP/Contents/MacOS/Sumika"
cp packaging/Info.plist "$APP/Contents/Info.plist"
cp packaging/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
printf 'APPL????' > "$APP/Contents/PkgInfo"
codesign --force --sign - "$APP"
echo "$APP"
