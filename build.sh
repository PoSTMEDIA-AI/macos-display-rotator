#!/bin/bash
# DisplayRotator 빌드.
#   ./build.sh           build/DisplayRotator.app 생성 (ad-hoc 서명, 개발용)
#   ./build.sh install   개발용 빌드를 /Applications에 설치하고 실행
#   ./build.sh dmg       개발용 build/DisplayRotator-<버전>-adhoc.dmg 생성 (다른 맥에서는 처음에 경고가 남)
#   ./build.sh release   Developer ID 서명 + Apple 공증 + 스테이플된 build/DisplayRotator-<버전>.dmg 생성
#                        Xcode에 TEAM_ID 팀(기본 POSTMEDIA (KR))의 계정이 로그인되어 있어야 한다.
set -euo pipefail
cd "$(dirname "$0")"

APP="build/DisplayRotator.app"
TEAM_ID="${TEAM_ID:-Z5MM7U5HGY}"
ACTION="${1:-build}"
case "$ACTION" in
    build|install|dmg|release) ;;
    *) echo "사용법: ./build.sh [install|dmg|release]" >&2; exit 2 ;;
esac

plist_value() { /usr/libexec/PlistBuddy -c "Print $1" Resources/Info.plist; }
VERSION="$(plist_value CFBundleShortVersionString)"
BUILD_NUMBER="$(plist_value CFBundleVersion)"
BUNDLE_ID="$(plist_value CFBundleIdentifier)"

# 앱 + Applications 바로가기 + 안내 파일로 DMG를 만든다.
make_dmg() {
    local app="$1" dmg="$2" staging
    staging="$(mktemp -d)"
    cp -R "$app" "$staging/"
    ln -s /Applications "$staging/Applications"
    cp "Resources/dmg/Read Me First.txt" "$staging/"
    rm -f "$dmg"
    hdiutil create -volname "DisplayRotator" -srcfolder "$staging" -fs HFS+ -format UDZO -ov "$dmg" >/dev/null
    rm -rf "$staging"
    echo "dmg: $dmg"
}

swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/DisplayRotator" "$APP/Contents/MacOS/DisplayRotator"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
# hardened runtime은 공증에 필요하다. release에서 Xcode가 Developer ID로 다시 서명한다.
codesign --force --options runtime --sign - "$APP"
echo "built: $APP"

if [[ "$ACTION" == "install" ]]; then
    pkill -x DisplayRotator || true
    rm -rf /Applications/DisplayRotator.app
    cp -R "$APP" /Applications/
    open /Applications/DisplayRotator.app
    echo "installed: /Applications/DisplayRotator.app"
fi

if [[ "$ACTION" == "dmg" ]]; then
    make_dmg "$APP" "build/DisplayRotator-$VERSION-adhoc.dmg"
fi

if [[ "$ACTION" == "release" ]]; then
    WORK="build/release"
    ARCHIVE="$WORK/DisplayRotator.xcarchive"
    rm -rf "$WORK"
    mkdir -p "$ARCHIVE/Products/Applications"
    cp -R "$APP" "$ARCHIVE/Products/Applications/"

    # SwiftPM 결과물을 Xcode 아카이브 형식으로 감싸서, Xcode에 로그인된 계정으로
    # 클라우드 관리 Developer ID 서명과 공증 업로드를 한다(앱 암호나 로컬 인증서 불필요).
    cat > "$ARCHIVE/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>ApplicationProperties</key>
    <dict>
        <key>ApplicationPath</key><string>Applications/DisplayRotator.app</string>
        <key>Architectures</key><array><string>arm64</string></array>
        <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
        <key>CFBundleShortVersionString</key><string>$VERSION</string>
        <key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
        <key>Team</key><string>$TEAM_ID</string>
    </dict>
    <key>ArchiveVersion</key><integer>2</integer>
    <key>CreationDate</key><date>$(date -u +%Y-%m-%dT%H:%M:%SZ)</date>
    <key>Name</key><string>DisplayRotator</string>
    <key>SchemeName</key><string>DisplayRotator</string>
</dict>
</plist>
PLIST
    cat > "$WORK/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key><string>developer-id</string>
    <key>destination</key><string>upload</string>
    <key>teamID</key><string>$TEAM_ID</string>
    <key>signingStyle</key><string>automatic</string>
</dict>
</plist>
PLIST

    echo "서명하고 공증용으로 업로드하는 중..."
    xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportOptionsPlist "$WORK/ExportOptions.plist" \
        -exportPath "$WORK/export" -allowProvisioningUpdates > "$WORK/export.log" 2>&1 \
        || { tail -20 "$WORK/export.log" >&2; exit 1; }

    echo "공증 결과를 기다리는 중(최대 15분)..."
    for attempt in $(seq 1 45); do
        if xcodebuild -exportNotarizedApp -archivePath "$ARCHIVE" -exportPath "$WORK/notarized" \
            > "$WORK/notarized.log" 2>&1; then
            break
        fi
        if [[ "$attempt" == 45 ]]; then tail -20 "$WORK/notarized.log" >&2; exit 1; fi
        sleep 20
    done

    RELEASE_APP="$WORK/notarized/DisplayRotator.app"
    xcrun stapler validate "$RELEASE_APP"
    spctl --assess --type execute "$RELEASE_APP"
    codesign -dv --verbose=2 "$RELEASE_APP" 2>&1 | grep -E "^Authority=Developer ID Application|^TeamIdentifier"
    make_dmg "$RELEASE_APP" "build/DisplayRotator-$VERSION.dmg"
fi
