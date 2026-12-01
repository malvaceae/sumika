if ! xcrun --find xcodebuild >/dev/null 2>&1; then
    if [ -d /Applications/Xcode.app ]; then
        DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
        export DEVELOPER_DIR
    else
        echo "Xcodeが見つかりません。Xcodeを入れてから実行してください。" >&2
        exit 1
    fi
fi
