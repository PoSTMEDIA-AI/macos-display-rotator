# DisplayRotator

맥북 **내장 화면**을 메뉴바에서 0° / 90° / 180° / 270°로 돌리는 앱입니다.
Apple Silicon 맥의 시스템 설정에는 내장 화면 회전 메뉴가 없어서 만들었습니다.

## 기능

- 메뉴바 아이콘 → 각도 선택 → 15초 확인창(유지 / 되돌리기, 시간이 다 되면 되돌림)
- `⌃⌥⌘R`: 가로(0°) ↔ 마지막 세로 각도(90° 또는 270°). 확인 없이 바로 적용
- 회전 상태 기억·재적용: 외장 모니터 연결이 바뀌거나 잠자기에서 깨어나 회전이 풀리면 다시 돌림
- 로그인 시 자동 실행(메뉴에서 켜기)
- 아이콘으로 상태 표시: 가로 ▭ / 세로 ▯

## 빌드와 설치

```sh
swift test              # 로직 단위 테스트
./build.sh              # build/DisplayRotator.app 생성 (ad-hoc 서명)
./build.sh install      # /Applications에 설치하고 실행
./build.sh dmg          # 개발용 DMG (ad-hoc 서명, 다른 맥에서는 처음에 경고)
./build.sh release      # 배포용 DMG (Developer ID 서명 + Apple 공증 + 스테이플)
```

`release`는 SwiftPM 결과물을 Xcode 아카이브 형식으로 감싼 뒤 `xcodebuild -exportArchive`로
**클라우드 관리 Developer ID 인증서**로 서명하고 공증까지 받습니다. 로컬 인증서나 앱 암호는 필요 없고,
Xcode에 `POSTMEDIA (KR)` 팀(`TEAM_ID`, 기본 `Z5MM7U5HGY`)의 Admin 이상 계정이 로그인되어 있으면 됩니다.
결과물 `build/DisplayRotator-<버전>.dmg`는 다른 맥에서 경고 없이 열립니다.

새 버전을 배포할 때는 `Resources/Info.plist`의 `CFBundleShortVersionString`과 `CFBundleVersion`을 올립니다.

Mac App Store와 TestFlight에는 올리지 않습니다. 회전에 비공개 API를 써서 App Store 심사 지침 2.5.1(공개 API만 허용)에 맞지 않습니다.

요구 사항: macOS 13 이상, Xcode(Swift 6 툴체인).

## 비상 복구

화면이 원하지 않는 방향으로 돌아가서 조작하기 어려우면:

1. 15초 확인창이 떠 있다면 아무것도 누르지 않고 기다리면 원래대로 돌아갑니다.
2. `⌃⌥⌘R`을 누르면 가로(0°)로 돌아갑니다(세로 상태일 때). 이 각도가 저장되므로 재적용도 가로를 유지합니다.
3. 그래도 안 되면 **먼저 앱을 끄고 저장된 각도를 지웁니다.** 앱이 켜져 있으면 "회전 상태 기억·재적용"이
   다른 방법으로 바꾼 각도를 약 2초 뒤에 다시 돌려놓습니다.
   ```sh
   pkill -x DisplayRotator
   defaults delete ai.postmedia.DisplayRotator
   ```
4. 그다음 `displayplacer list`로 내장 화면 ID를 확인하고
   `displayplacer "id:<내장 화면 ID> degree:0"`을 실행합니다(`brew install displayplacer`).
5. 그래도 안 되면 안전 모드로 부팅하면 디스플레이 설정이 초기화됩니다. 로그인 시 자동 실행을 켜두었다면
   일반 모드로 다시 로그인하기 전에 3번의 `defaults delete`를 해두세요. 그러지 않으면 로그인할 때 앱이
   저장된 각도를 다시 적용합니다.

## 주의

회전에는 macOS의 비공개 프레임워크(`MonitorPanel.framework`의 `MPDisplay setOrientation:`)를 씁니다.
macOS가 크게 업데이트되면 작동하지 않을 수 있습니다. 이때는 메뉴에
"회전 기능을 쓸 수 없음"이 표시되고 앱이 강제 종료되지는 않습니다.
