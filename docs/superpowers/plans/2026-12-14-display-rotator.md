# Display Rotator Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 메뉴바에서 맥북 내장 화면을 0°/90°/180°/270°로 돌리는 Swift 메뉴바 앱. 15초 확인창, ⌃⌥⌘R 토글, 회전 상태 재적용, 로그인 시 실행 기능을 포함한다.

**Architecture:** 화면과 무관한 로직(각도, 토글, 아이콘, 재적용 판단, 카운트다운, 설정)은 `RotatorCore` 라이브러리에 두고 Swift Testing으로 테스트한다. 비공개 API 호출은 작은 Objective-C 타깃 `MonitorPanelBridge`에 가둔다. AppKit 실행 파일 `DisplayRotator`는 이 둘을 엮고, 실제 회전은 손으로 확인한다.

**Tech Stack:** Swift 6.3 툴체인(Xcode 26.6), SwiftPM, AppKit, CoreGraphics, Carbon(단축키), ServiceManagement(로그인 항목), Objective-C(MonitorPanel 브리지), Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-14-display-rotator-design.md`

## Global Constraints

- 프로젝트 루트: `/Users/postmedia/Desktop/Works/display-rotator`
- 최소 OS: macOS 13 (`platforms: [.macOS(.v13)]`), arm64만 빌드
- `swift-tools-version: 6.0`, `swiftLanguageModes: [.v5]` (C 콜백 때문에 엄격한 동시성 검사는 끈다)
- 외부 패키지 의존성 없음
- 대상은 내장 화면만(`CGDisplayIsBuiltin`). 외장 화면은 메뉴에 보이지 않는다
- 메인 스레드를 막는 대기(sleep, busy-wait) 금지. 회전 완료는 Timer로 확인한다(0.1초 간격, 최대 10초)
- 손쉬운 사용 권한 요구 금지
- 번들 ID: `com.local.DisplayRotator`, 앱 이름: `DisplayRotator`, `LSUIElement = true`
- UI 문구는 한국어. 각도 표기는 `0°`, `90°`, `180°`, `270°`
- 커밋은 로컬에만 하고 push하지 않는다. 커밋 메시지 끝에 `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`

## Review Focus

1. **덮개를 닫고 외장 모니터만 쓰는 경우(내장 화면 없음)**: 메뉴에 "내장 화면을 찾을 수 없음"이 보이고 각도 항목은 비활성. 단축키와 재적용은 아무 동작도 하지 않고, 강제 종료가 없어야 한다. (Task 1·2 테스트와 Task 4 수동 확인)
2. **회전 실패·시간 초과·비공개 API 없음**: 오류 창을 띄우고 설정(`desiredAngle`)은 바꾸지 않는다. 강제 종료 금지. (Task 4 수동 확인)
3. **재적용 무한 반복**: 우리가 회전하면서 생긴 화면 변경 이벤트나 회전 실패 때문에 재적용이 계속 반복되면 안 된다. (Task 2 `ReapplyGate` 쿨다운 테스트)
4. **15초 확인창이 떠 있는 동안 단축키, 메뉴, 재적용 요청이 들어오는 경우**: 모두 무시한다. (Task 2 게이트 테스트와 Task 5 수동 확인)
5. **현재 각도와 같은 각도를 다시 고르는 경우**: 회전도 확인창도 없이 아무 일도 하지 않는다. (Task 1 `needsRotation` 테스트)

---

## File Structure

```
display-rotator/
├─ Package.swift
├─ build.sh                                  # .app 조립, ad-hoc 서명, install
├─ Resources/Info.plist
├─ Sources/
│  ├─ RotatorCore/
│  │  ├─ Angle.swift                         # Angle enum
│  │  ├─ RotationPolicy.swift                # toggleTarget, iconSymbol, needsRotation
│  │  ├─ Preferences.swift                   # UserDefaults 래퍼
│  │  ├─ ReapplyGate.swift                   # 재적용 판단과 쿨다운
│  │  └─ ConfirmCountdown.swift              # 15초 카운트다운 상태
│  ├─ MonitorPanelBridge/
│  │  ├─ include/MonitorPanelBridge.h
│  │  └─ MonitorPanelBridge.m
│  └─ DisplayRotator/
│     ├─ main.swift                          # NSApplication 시작(.accessory)
│     ├─ AppDelegate.swift                   # 구성요소 연결
│     ├─ DisplayService.swift                # 내장 화면 찾기, 각도 읽기, 회전과 완료 확인
│     ├─ RotationCoordinator.swift           # 메뉴, 단축키, 재적용 흐름
│     ├─ ConfirmPanel.swift                  # 15초 확인 NSAlert
│     ├─ StatusMenuController.swift          # NSStatusItem, 메뉴, 아이콘
│     ├─ HotKey.swift                        # Carbon 전역 단축키
│     ├─ ReapplyMonitor.swift                # 화면 변경과 깨어남 감지, 2초 디바운스
│     └─ LoginItem.swift                     # SMAppService 래퍼
└─ Tests/RotatorCoreTests/
   ├─ AngleAndPolicyTests.swift
   ├─ PreferencesTests.swift
   ├─ ReapplyGateTests.swift
   └─ ConfirmCountdownTests.swift
```

---

### Task 1: 패키지 골격과 각도·정책 로직

**Files:**
- Create: `Package.swift`, `.gitignore`(`.build/`, `build/`, `.swiftpm/`, `*.xcodeproj`)
- Create: `Sources/RotatorCore/Angle.swift`, `Sources/RotatorCore/RotationPolicy.swift`
- Create: `Sources/DisplayRotator/main.swift` (빈 앱 시작만: `NSApplication.shared`, `.accessory`, `run()`)
- Create: `Sources/MonitorPanelBridge/include/MonitorPanelBridge.h`, `Sources/MonitorPanelBridge/MonitorPanelBridge.m` (Task 3에서 채운다. 여기서는 빌드가 통과할 만큼만 비워둔 함수)
- Test: `Tests/RotatorCoreTests/AngleAndPolicyTests.swift`

**Interfaces:**
- Produces:
  - `public enum Angle: Int, CaseIterable, Sendable { case d0 = 0, d90 = 90, d180 = 180, d270 = 270 }`
    - `public init?(degrees: Double)`: 반올림한 뒤 360으로 나눈 양의 나머지로 정규화(-90 → .d270, 450 → .d90). 90의 배수가 아니면 nil
    - `public var isPortrait: Bool` (.d90, .d270)
    - `public var label: String` (`"90°"`)
  - `public enum RotationPolicy`
    - `static func toggleTarget(current: Angle, lastPortrait: Angle) -> Angle`: current가 .d0이면 lastPortrait(세로가 아니면 .d90), 그 외(.d180 포함)는 .d0
    - `static func iconSymbol(for angle: Angle?) -> String`: 세로면 `"rectangle.portrait"`, 가로면 `"rectangle"`, nil이면 `"rectangle.dashed"`
    - `static func needsRotation(current: Angle?, target: Angle) -> Bool`: current가 nil이 아니고 target과 다를 때만 true

- [ ] **Step 1: 저장소 초기화.** 프로젝트 루트에서 `git init`을 실행하고 `.gitignore`를 만든다. 이미 있는 `docs/`를 첫 커밋으로 남긴다(`docs: add design spec and plan`).
- [ ] **Step 2: `Package.swift` 작성.** 타깃은 `RotatorCore`(library target), `MonitorPanelBridge`(ObjC target, `linkerSettings: [.linkedFramework("Foundation")]`), `DisplayRotator`(executableTarget, 의존: 앞의 두 타깃, `linkedFramework("AppKit")`, `("Carbon")`, `("ServiceManagement")`), `RotatorCoreTests`(testTarget). `platforms`와 `swiftLanguageModes`는 Global Constraints의 값을 쓴다.
- [ ] **Step 3: 실패하는 테스트 작성** (`import Testing`, `@testable import RotatorCore`)

```swift
@Test func angleNormalizesDegrees() {
    #expect(Angle(degrees: 90.0) == .d90)
    #expect(Angle(degrees: -90.0) == .d270)
    #expect(Angle(degrees: 450.0) == .d90)
    #expect(Angle(degrees: 89.6) == .d90)
    #expect(Angle(degrees: 45.0) == nil)
}
@Test func angleLabelAndPortrait() {
    #expect(Angle.d270.label == "270°")
    #expect(Angle.d90.isPortrait && Angle.d270.isPortrait)
    #expect(!Angle.d0.isPortrait && !Angle.d180.isPortrait)
}
@Test func toggleGoesToLastPortraitFromLandscape() {
    #expect(RotationPolicy.toggleTarget(current: .d0, lastPortrait: .d270) == .d270)
    #expect(RotationPolicy.toggleTarget(current: .d0, lastPortrait: .d180) == .d90)  // 세로가 아니면 기본 90°
}
@Test func toggleReturnsToZeroFromAnyRotation() {
    #expect(RotationPolicy.toggleTarget(current: .d90, lastPortrait: .d90) == .d0)
    #expect(RotationPolicy.toggleTarget(current: .d180, lastPortrait: .d90) == .d0)
}
@Test func iconSymbolByOrientation() {
    #expect(RotationPolicy.iconSymbol(for: .d0) == "rectangle")
    #expect(RotationPolicy.iconSymbol(for: .d180) == "rectangle")
    #expect(RotationPolicy.iconSymbol(for: .d90) == "rectangle.portrait")
    #expect(RotationPolicy.iconSymbol(for: nil) == "rectangle.dashed")       // Review Focus 1
}
@Test func sameAngleOrMissingDisplayNeedsNoRotation() {               // Review Focus 5, 1
    #expect(!RotationPolicy.needsRotation(current: .d90, target: .d90))
    #expect(!RotationPolicy.needsRotation(current: nil, target: .d90))
    #expect(RotationPolicy.needsRotation(current: .d0, target: .d90))
}
```

- [ ] **Step 4: 실패 확인.** `swift test`를 실행한다. 기대 결과: `Angle`/`RotationPolicy`가 없어서 컴파일 오류.
- [ ] **Step 5: Interfaces에 적힌 시그니처대로 `Angle.swift`와 `RotationPolicy.swift`를 구현한다.**
- [ ] **Step 6: 통과 확인.** `swift test`의 기대 결과: 6개 테스트 통과. `swift build`도 성공해야 한다(빈 앱과 브리지 포함).
- [ ] **Step 7: 커밋** `feat: scaffold package with Angle and RotationPolicy`

---

### Task 2: 설정·재적용 게이트·카운트다운

**Files:**
- Create: `Sources/RotatorCore/Preferences.swift`, `ReapplyGate.swift`, `ConfirmCountdown.swift`
- Test: `Tests/RotatorCoreTests/PreferencesTests.swift`, `ReapplyGateTests.swift`, `ConfirmCountdownTests.swift`

**Interfaces:**
- Consumes: `Angle` (Task 1)
- Produces:
  - `public final class Preferences`: `init(defaults: UserDefaults = .standard)`
    - `var desiredAngle: Angle` (키 `"desiredAngle"`, 기본 .d0)
    - `var lastPortraitAngle: Angle` (키 `"lastPortraitAngle"`, 기본 .d90)
    - `var reapplyEnabled: Bool` (키 `"reapplyEnabled"`, 기본 true)
    - `func recordKept(_ angle: Angle)`: desiredAngle을 저장하고, angle이 세로면 lastPortraitAngle도 저장
  - `public struct ReapplyGate`: `init(cooldown: TimeInterval = 10)`
    - `mutating func shouldAttempt(current: Angle?, desired: Angle, enabled: Bool, confirmPending: Bool, now: Date) -> Bool`: 다음 조건을 모두 만족하면 true를 반환하고 시도 시각을 기록한다. enabled, confirmPending이 아님, current가 nil이 아님, current ≠ desired, 마지막 시도 후 cooldown 경과
  - `public enum ConfirmOutcome: Sendable { case keep, revert }`
  - `public struct ConfirmCountdown`: `init(previous: Angle, seconds: Int = 15)`
    - `private(set) var remaining: Int`
    - `mutating func tick() -> ConfirmOutcome?`: remaining을 1 줄이고, 0이 되면 `.revert`, 아니면 nil
    - `var message: String`: `"\(remaining)초 후 \(previous.label)로 되돌립니다."`

- [ ] **Step 1: 실패하는 테스트 작성.** Preferences는 테스트마다 `UserDefaults(suiteName: "test.\(UUID())")!`를 쓴다.

```swift
// PreferencesTests
@Test func defaults() { let p = Preferences(defaults: freshDefaults())
    #expect(p.desiredAngle == .d0); #expect(p.lastPortraitAngle == .d90); #expect(p.reapplyEnabled) }
@Test func recordKeptPortraitUpdatesBoth() { let d = freshDefaults(); let p = Preferences(defaults: d)
    p.recordKept(.d270)
    let reloaded = Preferences(defaults: d)
    #expect(reloaded.desiredAngle == .d270); #expect(reloaded.lastPortraitAngle == .d270) }
@Test func recordKeptLandscapeKeepsLastPortrait() { let p = Preferences(defaults: freshDefaults())
    p.recordKept(.d270); p.recordKept(.d0)
    #expect(p.desiredAngle == .d0); #expect(p.lastPortraitAngle == .d270) }

// ReapplyGateTests  (t0 = Date(timeIntervalSince1970: 0))
@Test func attemptsWhenDrifted() { var g = ReapplyGate()
    #expect(g.shouldAttempt(current: .d0, desired: .d90, enabled: true, confirmPending: false, now: t0)) }
@Test func skipsWhenMatchingDisabledPendingOrNoDisplay() { var g = ReapplyGate()   // Review Focus 1, 4
    #expect(!g.shouldAttempt(current: .d90, desired: .d90, enabled: true,  confirmPending: false, now: t0))
    #expect(!g.shouldAttempt(current: .d0,  desired: .d90, enabled: false, confirmPending: false, now: t0))
    #expect(!g.shouldAttempt(current: .d0,  desired: .d90, enabled: true,  confirmPending: true,  now: t0))
    #expect(!g.shouldAttempt(current: nil,  desired: .d90, enabled: true,  confirmPending: false, now: t0)) }
@Test func cooldownBlocksRepeatAttempts() { var g = ReapplyGate(cooldown: 10)     // Review Focus 3
    #expect(g.shouldAttempt(current: .d0, desired: .d90, enabled: true, confirmPending: false, now: t0))
    #expect(!g.shouldAttempt(current: .d0, desired: .d90, enabled: true, confirmPending: false, now: t0 + 3))
    #expect(g.shouldAttempt(current: .d0, desired: .d90, enabled: true, confirmPending: false, now: t0 + 11)) }
@Test func skippedChecksDoNotStartCooldown() { var g = ReapplyGate(cooldown: 10)
    #expect(!g.shouldAttempt(current: .d90, desired: .d90, enabled: true, confirmPending: false, now: t0))
    #expect(g.shouldAttempt(current: .d0, desired: .d90, enabled: true, confirmPending: false, now: t0 + 1)) }

// ConfirmCountdownTests
@Test func countsDownFifteenThenReverts() { var c = ConfirmCountdown(previous: .d0)
    #expect(c.remaining == 15); #expect(c.message == "15초 후 0°로 되돌립니다.")
    for _ in 0..<14 { #expect(c.tick() == nil) }
    #expect(c.remaining == 1); #expect(c.tick() == .revert); #expect(c.remaining == 0) }
```

- [ ] **Step 2: 실패 확인.** `swift test`의 기대 결과: 새 타입이 없어서 컴파일 오류.
- [ ] **Step 3: Interfaces대로 세 파일을 구현한다.** Preferences는 rawValue Int로 저장하고, 저장된 값이 없거나 잘못됐으면 기본값을 쓴다.
- [ ] **Step 4: 통과 확인.** `swift test`의 기대 결과: Task 1을 포함해 14개 통과.
- [ ] **Step 5: 커밋** `feat: add Preferences, ReapplyGate, ConfirmCountdown`

---

### Task 3: 비공개 API 브리지·DisplayService·메뉴바 최소 앱·build.sh

이 작업이 가장 위험한 연결 지점이라 먼저 한다. 끝나면 메뉴에서 각도를 고르면 확인창 없이 바로 돌아간다.

**Files:**
- Modify: `Sources/MonitorPanelBridge/include/MonitorPanelBridge.h`, `MonitorPanelBridge.m`
- Create: `Sources/DisplayRotator/DisplayService.swift`, `StatusMenuController.swift`, `AppDelegate.swift`
- Modify: `Sources/DisplayRotator/main.swift` (AppDelegate 연결)
- Create: `Resources/Info.plist`, `build.sh`

**Interfaces:**
- Consumes: `Angle`, `RotationPolicy` (Task 1)
- Produces:
  - C 함수: `BOOL MPBridgeIsAvailable(void);`, `BOOL MPBridgeRequestRotation(uint32_t displayID, int degrees);`
  - `enum RotationError: Error { case unavailable, noBuiltInDisplay, timedOut(last: Angle?) }`
  - `final class DisplayService`
    - `var isRotationAvailable: Bool`
    - `func builtInDisplayID() -> CGDirectDisplayID?`
    - `func currentBuiltInAngle() -> Angle?`
    - `func rotateBuiltIn(to target: Angle, completion: @escaping (Result<Angle, RotationError>) -> Void)`
  - `final class StatusMenuController: NSObject, NSMenuDelegate`: `init(display: DisplayService, onSelectAngle: @escaping (Angle) -> Void)`, `func refreshIcon()` (Task 4 이후 init 인자가 늘어난다)

- [ ] **Step 1: 브리지 구현.** `MPBridgeIsAvailable`은 `dispatch_once`로 `[[NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/MonitorPanel.framework"] load]`를 한 번만 실행한다. 그다음 `NSClassFromString(@"MPDisplay")`가 있고, 인스턴스가 `initWithCGSDisplayID:`와 `setOrientation:`에 응답하는지 확인한다. `MPBridgeRequestRotation`은 사용할 수 없으면 NO를 반환하고, 사용할 수 있으면 `[[cls alloc] initWithCGSDisplayID:displayID]`로 만든 뒤 `setOrientation:degrees`를 부르고 YES를 반환한다. 셀렉터 선언은 `.m` 안의 `@interface NSObject (MPDisplayPrivate)` 카테고리로 한다. ARC가 켜져 있는지 확인한다(SwiftPM 기본값). 꺼져 있으면 `unsafeFlags` 없이 `release`를 직접 호출한다. 참고 구현: displayplacer `src/MonitorPanel.m`.
- [ ] **Step 2: DisplayService 구현.** 내장 화면은 `CGGetOnlineDisplayList`로 찾아 `CGDisplayIsBuiltin`으로 고르고, 각도는 `Angle(degrees: CGDisplayRotation(id))`로 읽는다. `rotateBuiltIn`의 흐름은 이렇다.
  - 사용할 수 없으면 `.unavailable`, 내장 화면이 없으면 `.noBuiltInDisplay`로 바로 완료한다.
  - 요청을 보낸 뒤 메인 런루프에서 `Timer`(0.1초)로 각도를 확인한다. 같아지면 `.success(target)`, 10초가 지나면 `.timedOut(last:)`로 끝낸다.
- [ ] **Step 3: StatusMenuController 최소 구현.** `NSStatusItem`(variableLength)을 만들고 아이콘에 `NSImage(systemSymbolName: RotationPolicy.iconSymbol(for:), accessibilityDescription: "화면 회전")`(`isTemplate = true`)을 쓴다. 메뉴는 `menuNeedsUpdate(_:)`가 불릴 때마다 다시 만든다.
  - 제목: `"내장 화면 — 현재 \(angle.label)"`(비활성)
  - 각도 4개: 현재 각도에 체크 표시
  - 구분선, `"디스플레이 설정 열기…"`(`x-apple.systempreferences:com.apple.Displays-Settings.extension`), `"종료"`(⌘Q)
  - 내장 화면이 없으면 제목을 `"내장 화면을 찾을 수 없음"`으로 바꾸고 각도 항목을 비활성화한다.
  - `isRotationAvailable == false`이면 제목을 `"회전 기능을 쓸 수 없음 (macOS 비공개 API 없음)"`으로 바꾸고 각도 항목을 비활성화한다.
- [ ] **Step 4: AppDelegate 임시 연결.** 각도를 고르면 `needsRotation`을 확인한 뒤 `rotateBuiltIn`을 부르고, 완료되면 `refreshIcon()`을 호출한다. 실패하면 NSAlert(제목 `"화면을 회전하지 못했습니다"`, 본문은 오류 종류별 한 줄)를 띄운다. Task 4에서 Coordinator로 옮긴다.
- [ ] **Step 5: `Resources/Info.plist`와 `build.sh` 작성.**
  - Info.plist 키: `CFBundleIdentifier`, `CFBundleName`/`CFBundleExecutable` = `DisplayRotator`, `CFBundlePackageType` = `APPL`, `CFBundleShortVersionString` = `1.0`, `LSMinimumSystemVersion` = `13.0`, `LSUIElement` = true
  - `build.sh`: `swift build -c release`을 실행하고 `build/DisplayRotator.app/Contents/{MacOS,Info.plist}`를 조립한 뒤 `codesign --force --sign - build/DisplayRotator.app`으로 서명한다.
  - `./build.sh install`: 실행 중인 `DisplayRotator`를 종료(`pkill -x DisplayRotator || true`)한 뒤 `/Applications/DisplayRotator.app`으로 복사하고 실행한다.
  - `set -euo pipefail`
- [ ] **Step 6: 빌드 확인.** `./build.sh && open build/DisplayRotator.app`을 실행한다. 기대 결과: 메뉴바에 가로 직사각형 아이콘이 생기고, 메뉴 제목이 `내장 화면 — 현재 0°`, 0°에 ✓ 표시.
- [ ] **Step 7: 수동 회전 확인.** 시작 전에 `~/restore-displays.sh`가 있는지 확인한다(비상 복구용). 메뉴에서 90°를 고른다. 기대 결과: 내장 화면이 세로로 바뀌고 아이콘이 세로 직사각형이 되며, 메뉴에 `현재 90°` ✓가 표시된다. 0°를 다시 고르면 원래대로 돌아온다.
- [ ] **Step 8: 커밋** `feat: rotate built-in display from menu bar via MonitorPanel`

---

### Task 4: 15초 확인 흐름과 RotationCoordinator

**Files:**
- Create: `Sources/DisplayRotator/RotationCoordinator.swift`, `ConfirmPanel.swift`
- Modify: `AppDelegate.swift`(임시 흐름 제거 후 Coordinator로 연결), `StatusMenuController.swift`(`onSelectAngle` → coordinator)

**Interfaces:**
- Consumes: `DisplayService`, `RotationError` (Task 3), `Preferences`, `ConfirmCountdown`, `ConfirmOutcome`, `RotationPolicy` (Task 1·2)
- Produces:
  - `enum ConfirmPanel { static func run(previous: Angle, seconds: Int = 15) -> ConfirmOutcome }`
  - `final class RotationCoordinator`: `init(display: DisplayService, prefs: Preferences, onStateChange: @escaping () -> Void)`
    - `private(set) var isConfirmPending: Bool`, `private(set) var isBusy: Bool`
    - `func rotateFromMenu(to target: Angle)`
    - `func toggleFromHotKey()` (Task 5에서 구현, 여기서는 시그니처만)
    - `func reapplyIfNeeded()` (Task 6에서 구현, 여기서는 시그니처만)

- [ ] **Step 1: ConfirmPanel 구현.** `NSApp.activate(ignoringOtherApps: true)`를 부른 뒤 NSAlert를 띄운다.
  - 제목: `"화면 회전을 유지할까요?"`, 본문: `countdown.message`
  - 버튼: `"유지"`(기본, Return), `"되돌리기"`(Esc)
  - 1초짜리 `Timer`를 `RunLoop.main`의 `.modalPanel` 모드에 추가하고, 매 초 `tick()`을 부른 뒤 `informativeText`를 갱신한다. `.revert`가 나오면 `NSApp.abortModal()`을 부른다.
  - 결과 매핑: 첫 번째 버튼은 `.keep`, 그 외(두 번째 버튼, abort)는 `.revert`
- [ ] **Step 2: `rotateFromMenu` 구현.**
  - `isBusy`나 `isConfirmPending`이면 무시한다(Review Focus 4).
  - `needsRotation`이 false면 무시한다(Review Focus 5).
  - 실행 순서:
    1. 이전 각도를 기억한다.
    2. `isBusy = true` 상태로 `rotateBuiltIn`을 부른다.
    3. 성공하면 `isConfirmPending = true`로 두고 `ConfirmPanel.run`을 실행한다.
    4. `.keep`이면 `prefs.recordKept(target)`을 부른다. `.revert`이면 이전 각도로 `rotateBuiltIn`을 부르고, 설정은 바꾸지 않는다.
    5. `isConfirmPending = false`, `isBusy = false`로 돌리고 `onStateChange()`를 부른다.
  - 실패하면 Task 3과 같은 오류 창을 띄우고 설정은 바꾸지 않는다(Review Focus 2). 오류 창 함수는 Coordinator로 옮겨 `private func presentError(_ error: RotationError)`로 둔다.
- [ ] **Step 3: 연결.** AppDelegate가 Preferences, DisplayService, Coordinator, StatusMenuController를 만든다. `onStateChange`는 `menuController.refreshIcon()`.
- [ ] **Step 4: 빌드와 테스트.** `swift test`(14개 통과)를 실행하고 `./build.sh && open build/DisplayRotator.app`을 실행한다.
- [ ] **Step 5: 수동 확인 (네 가지).**
  - (a) 90°를 고르고 '유지'를 누르면 세로가 유지된다. `defaults read com.local.DisplayRotator desiredAngle`의 결과가 `90`이다.
  - (b) 180°를 고르고 15초 동안 기다리면 90°로 돌아간다. desiredAngle은 `90` 그대로다.
  - (c) 270°를 고르고 '되돌리기'를 누르면 90°로 돌아간다.
  - (d) 현재 각도를 다시 고르면 아무 일도 일어나지 않는다.
  - 마지막으로 0°를 고르고 '유지'를 누른다.
- [ ] **Step 6: 커밋** `feat: add 15-second confirm flow via RotationCoordinator`

---

### Task 5: ⌃⌥⌘R 전역 단축키

**Files:**
- Create: `Sources/DisplayRotator/HotKey.swift`
- Modify: `RotationCoordinator.swift`(`toggleFromHotKey`), `AppDelegate.swift`, `StatusMenuController.swift`(메뉴 항목 추가)

**Interfaces:**
- Consumes: `RotationCoordinator` (Task 4), `RotationPolicy.toggleTarget`, `Preferences.lastPortraitAngle`
- Produces: `final class HotKey { init?(keyCode: UInt32 = 15 /* kVK_ANSI_R */, modifiers: UInt32 = UInt32(cmdKey | optionKey | controlKey), handler: @escaping () -> Void) }`. `RegisterEventHotKey`가 실패하면 nil을 반환한다. deinit에서 등록을 해제한다.

- [ ] **Step 1: HotKey 구현.** `GetApplicationEventTarget()`에 `kEventClassKeyboard`/`kEventHotKeyPressed` 핸들러를 `InstallEventHandler`로 등록한다. self는 `Unmanaged`로 userData에 넘긴다. 서명 값은 `OSType`(`"DRot"`)으로 한다.
- [ ] **Step 2: `toggleFromHotKey` 구현.**
  - `isBusy`나 `isConfirmPending`이면 무시한다.
  - 현재 각도가 nil이면 무시한다(Review Focus 1).
  - 목표 각도는 `toggleTarget(current:lastPortrait:)`로 정한다.
  - 확인창 없이 `rotateBuiltIn`을 부르고, 성공하면 `prefs.recordKept(target)`, 실패하면 `presentError`를 부른다. 끝나면 `onStateChange()`를 부른다.
- [ ] **Step 3: 메뉴 항목 추가.** 각도 항목 아래에 `"가로↔세로 전환"` 항목을 넣는다. `keyEquivalent "r"`, modifier는 `[.control, .option, .command]`이고, 표시용이면서 클릭해도 `toggleFromHotKey`가 실행된다. HotKey 생성이 nil이면 항목 제목을 `"가로↔세로 전환 (단축키 등록 실패)"`로 바꾼다. StatusMenuController init에 `onToggle: @escaping () -> Void`와 `hotKeyRegistered: Bool`을 추가한다.
- [ ] **Step 4: 수동 확인.**
  - 다른 앱이 앞에 있을 때 ⌃⌥⌘R을 누르면 바로 90°로 돌아간다(확인창 없음). 다시 누르면 0°로 돌아온다.
  - 메뉴에서 270°를 '유지'한 뒤 0°로 '유지'하고 ⌃⌥⌘R을 누르면 270°가 된다.
  - 15초 확인창이 떠 있는 동안 ⌃⌥⌘R을 누르면 무시된다.
- [ ] **Step 5: 커밋** `feat: add ctrl-opt-cmd-R landscape/portrait toggle`

---

### Task 6: 회전 상태 기억·재적용

**Files:**
- Create: `Sources/DisplayRotator/ReapplyMonitor.swift`
- Modify: `RotationCoordinator.swift`(`reapplyIfNeeded`), `AppDelegate.swift`, `StatusMenuController.swift`(토글 항목)

**Interfaces:**
- Consumes: `ReapplyGate`, `Preferences.reapplyEnabled`/`desiredAngle` (Task 2), `RotationCoordinator` (Task 4)
- Produces: `final class ReapplyMonitor { init(debounce: TimeInterval = 2.0, onSettled: @escaping () -> Void); func start() }`

- [ ] **Step 1: ReapplyMonitor 구현.** 두 가지 이벤트를 받는다.
  - `CGDisplayRegisterReconfigurationCallback`: `beginConfigurationFlag` 이벤트는 무시한다. userInfo로 `Unmanaged` self를 넘기고, 메인 큐로 넘겨 처리한다.
  - `NSWorkspace.shared.notificationCenter`의 `didWakeNotification`
  - 이벤트가 올 때마다 디바운스 Timer(2초)를 다시 시작하고, 시간이 다 되면 `onSettled()`를 부른다.
- [ ] **Step 2: `reapplyIfNeeded` 구현.** Coordinator가 `ReapplyGate`를 가진다. `isBusy`면 무시한다. `gate.shouldAttempt(current:desired:enabled:confirmPending:now: Date())`가 true일 때만 `rotateBuiltIn(to: desiredAngle)`을 부른다. 재적용이 실패해도 오류 창은 띄우지 않고 `NSLog`만 남긴다. 사용자가 하지 않은 동작이라 창을 띄우지 않는다. 끝나면 `onStateChange()`를 부른다. 아이콘은 이벤트마다 갱신되도록, 재적용 여부와 상관없이 `onSettled`에서 `onStateChange()`도 호출한다.
- [ ] **Step 3: 연결.** AppDelegate가 ReapplyMonitor를 시작하고 `onSettled`를 `coordinator.reapplyIfNeeded()`에 연결한다. 앱이 시작될 때도 한 번 `reapplyIfNeeded()`를 부른다.
- [ ] **Step 4: 메뉴 항목 추가.** 구분선 아래에 `"회전 상태 기억·재적용"` 항목을 넣는다. 체크 상태는 `prefs.reapplyEnabled`이고, 클릭하면 값을 반전한다.
- [ ] **Step 5: 수동 확인.**
  - 90°를 '유지'한 상태에서 Dell 케이블을 뺐다 꽂는다. macOS가 회전을 풀면 약 2초 뒤 90°로 다시 돌아간다.
  - 잠자기에서 깨어난 뒤에도 90°가 유지된다.
  - 재적용을 끈 상태에서는 다시 돌리지 않는다.
  - `log stream --predicate 'process == "DisplayRotator"'`로 재적용이 반복되지 않는지 확인한다.
- [ ] **Step 6: 커밋** `feat: remember and reapply built-in rotation after display changes`

---

### Task 7: 로그인 시 자동 실행·설치·최종 확인

**Files:**
- Create: `Sources/DisplayRotator/LoginItem.swift`
- Modify: `StatusMenuController.swift`(토글 항목), `AppDelegate.swift`
- Create: `README.md` (빌드, 설치, 비상 복구 방법)

**Interfaces:**
- Produces: `enum LoginItem { static var isEnabled: Bool; static func setEnabled(_ enabled: Bool) throws }` (`SMAppService.mainApp`의 `status == .enabled`, `register()`/`unregister()`)

- [ ] **Step 1: LoginItem과 메뉴 항목 구현.** `"로그인 시 자동 실행"` 항목의 체크 상태는 `LoginItem.isEnabled`이다. 클릭하면 값을 반전하고, 실패하면 NSAlert(`"로그인 항목을 바꾸지 못했습니다"`와 `error.localizedDescription`)를 띄운다. 메뉴 순서는 스펙의 "메뉴 구성"과 같아야 한다.
- [ ] **Step 2: README 작성.** 빌드(`./build.sh`), 설치(`./build.sh install`), 테스트(`swift test`), 비상 복구 방법을 적는다. 비상 복구: `displayplacer "id:<내장 ID> degree:0"`, 또는 안전 모드로 부팅하거나 `~/restore-displays.sh`를 실행한다. 비공개 API를 쓰기 때문에 macOS가 업데이트되면 깨질 수 있다는 점도 적는다.
- [ ] **Step 3: 설치와 최종 확인.** `swift test`(14개 통과)를 실행한 뒤 `./build.sh install`을 실행한다.
  - `/Applications/DisplayRotator.app`이 실행되고 Dock 아이콘이 없다.
  - 로그인 시 실행을 켜면 시스템 설정 > 일반 > 로그인 항목에 DisplayRotator가 나타난다.
  - Task 4~6의 수동 확인을 한 번씩 다시 한다.
  - 마지막에는 0°로 두고 끝낸다.
- [ ] **Step 4: 커밋** `feat: add launch-at-login toggle, README, install flow`
