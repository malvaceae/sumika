if ! xcrun --find xcodebuild >/dev/null 2>&1; then
    echo "Xcodeが選ばれていません。xcode-selectでXcodeを選ぶか、DEVELOPER_DIRにXcodeを指定してください。" >&2
    exit 1
fi
