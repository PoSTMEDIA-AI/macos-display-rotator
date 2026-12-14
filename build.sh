#!/bin/bash
# DisplayRotator.app 빌드.
#   ./build.sh           build/DisplayRotator.app 생성
#   ./build.sh install   /Applications에 설치하고 실행
#   ./build.sh dmg       배포용 build/DisplayRotator-<버전>.dmg 생성
set -euo pipefail
cd "$(dirname "$0")"

APP="build/DisplayRotator.app"
ACTION="${1:-build}"
case "$ACTION" in
    build|install|dmg) ;;
    *) echo "사용법: ./build.sh [install|dmg]" >&2; exit 2 ;;
esac

swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN_DIR/DisplayRotator" "$APP/Contents/MacOS/DisplayRotator"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"
echo "built: $APP"

if [[ "$ACTION" == "install" ]]; then
    pkill -x DisplayRotator || true
    rm -rf /Applications/DisplayRotator.app
    cp -R "$APP" /Applications/
    open /Applications/DisplayRotator.app
    echo "installed: /Applications/DisplayRotator.app"
fi

if [[ "$ACTION" == "dmg" ]]; then
    VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Resources/Info.plist)"
    DMG="build/DisplayRotator-$VERSION.dmg"
    STAGING="$(mktemp -d)"
    trap 'rm -rf "$STAGING"' EXIT
    cp -R "$APP" "$STAGING/"
    ln -s /Applications "$STAGING/Applications"
    cp "Resources/dmg/처음 실행하기.txt" "$STAGING/"
    rm -f "$DMG"
    hdiutil create -volname "DisplayRotator" -srcfolder "$STAGING" -fs HFS+ -format UDZO -ov "$DMG" >/dev/null
    codesign --force --sign - "$DMG"
    echo "dmg: $DMG"
fi
