import AppKit
import RotatorCore

/// 메뉴·단축키·재적용에서 오는 회전 요청을 한곳에서 처리한다.
final class RotationCoordinator {
    private let display: DisplayService
    private let prefs: Preferences
    private let onStateChange: () -> Void

    private(set) var isConfirmPending = false
    private(set) var isBusy = false
    private var reapplyGate = ReapplyGate()

    init(display: DisplayService, prefs: Preferences, onStateChange: @escaping () -> Void) {
        self.display = display
        self.prefs = prefs
        self.onStateChange = onStateChange
    }

    /// 메뉴에서 고른 각도로 회전하고 15초 확인창을 띄운다.
    func rotateFromMenu(to target: Angle) {
        guard !isBusy, !isConfirmPending else { return }
        guard let previous = display.currentBuiltInAngle(),
              RotationPolicy.needsRotation(current: previous, target: target) else { return }

        isBusy = true
        display.rotateBuiltIn(to: target) { [weak self] result in
            guard let self else { return }
            switch result {
            case .failure(let error):
                self.finish()
                self.presentError(error)
            case .success:
                self.onStateChange()
                self.isConfirmPending = true
                // Timer 콜백 밖에서 모달을 띄운다.
                DispatchQueue.main.async { self.confirm(target: target, previous: previous) }
            }
        }
    }

    /// ⌃⌥⌘R: 가로(0°) ↔ 마지막 세로 각도. 확인 없이 바로 적용한다.
    func toggleFromHotKey() {
        guard !isBusy, !isConfirmPending, let current = display.currentBuiltInAngle() else { return }
        let target = RotationPolicy.toggleTarget(current: current, lastPortrait: prefs.lastPortraitAngle)

        isBusy = true
        display.rotateBuiltIn(to: target) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success:
                self.prefs.recordKept(target)
                self.finish()
            case .failure(let error):
                self.finish()
                self.presentError(error)
            }
        }
    }

    /// 회전이 풀렸으면 마지막으로 유지한 각도로 다시 돌린다. 게이트가 반복 시도를 막는다.
    func reapplyIfNeeded() {
        guard !isBusy else { return }
        let desired = prefs.desiredAngle
        guard reapplyGate.shouldAttempt(
            current: display.currentBuiltInAngle(),
            desired: desired,
            enabled: prefs.reapplyEnabled,
            confirmPending: isConfirmPending,
            now: Date()
        ) else { return }

        isBusy = true
        display.rotateBuiltIn(to: desired) { [weak self] result in
            // 사용자가 직접 한 동작이 아니므로 실패해도 창을 띄우지 않는다.
            if case .failure(let error) = result {
                NSLog("DisplayRotator: 회전 재적용 실패 — %@", error.message)
            }
            self?.finish()
        }
    }

    // MARK: Private

    private func confirm(target: Angle, previous: Angle) {
        let outcome = ConfirmPanel.run(previous: previous)
        isConfirmPending = false
        switch outcome {
        case .keep:
            prefs.recordKept(target)
            finish()
        case .revert:
            display.rotateBuiltIn(to: previous) { [weak self] result in
                self?.finish()
                if case .failure(let error) = result { self?.presentError(error) }
            }
        }
    }

    private func finish() {
        isBusy = false
        onStateChange()
    }

    private func presentError(_ error: RotationError) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "화면을 회전하지 못했습니다"
        alert.informativeText = error.message
        alert.runModal()
    }
}
