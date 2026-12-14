#!/bin/bash
# DisplayRotator.app 빌드. `./build.sh install`은 /Applications에 설치하고 실행한다.
set -euo pipefail
cd "$(dirname "$0")"

APP="build/DisplayRotator.app"

swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN_DIR/DisplayRotator" "$APP/Contents/MacOS/DisplayRotator"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"
echo "built: $APP"

if [[ "${1:-}" == "install" ]]; then
    pkill -x DisplayRotator || true
    rm -rf /Applications/DisplayRotator.app
    cp -R "$APP" /Applications/
    open /Applications/DisplayRotator.app
    echo "installed: /Applications/DisplayRotator.app"
fi
