import AppKit
import RotatorCore

/// 메뉴·단축키·재적용에서 오는 회전 요청을 한곳에서 처리한다.
final class RotationCoordinator {
    private let display: DisplayService
    private let prefs: Preferences
    private let onStateChange: () -> Void

    private(set) var isConfirmPending = false
    private(set) var isBusy = false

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

    /// Task 6에서 구현한다.
    func reapplyIfNeeded() {}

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
