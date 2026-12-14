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
    private var recheckTimer: Timer?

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

    /// 회전이 풀렸으면 마지막으로 유지한 각도로 다시 돌린다.
    /// 바쁘면 미뤘다가 끝난 뒤, 쿨다운 중이면 끝난 뒤 다시 확인한다(ReapplyGate).
    func reapplyIfNeeded(trigger: ReapplyTrigger = .event) {
        let desired = prefs.desiredAngle
        let decision = reapplyGate.evaluate(
            current: display.currentBuiltInAngle(),
            desired: desired,
            enabled: prefs.reapplyEnabled,
            blocked: isBusy || isConfirmPending,
            trigger: trigger,
            now: Date()
        )

        switch decision {
        case .skip, .deferred:
            return
        case .retry(let delay):
            scheduleRecheck(after: delay)
        case .attempt:
            isBusy = true
            display.rotateBuiltIn(to: desired) { [weak self] result in
                guard let self else { return }
                var succeeded = true
                // 사용자가 직접 한 동작이 아니므로 실패해도 창을 띄우지 않는다.
                if case .failure(let error) = result {
                    succeeded = false
                    NSLog("DisplayRotator: reapply failed — %@", error.message)
                }
                self.reapplyGate.attemptFinished(succeeded: succeeded, now: Date())
                self.finish()
            }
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
        if reapplyGate.takePendingRecheck() {
            reapplyIfNeeded(trigger: .recheck)
        }
    }

    private func scheduleRecheck(after delay: TimeInterval) {
        recheckTimer?.invalidate()
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            self?.reapplyIfNeeded(trigger: .recheck)
        }
        RunLoop.main.add(timer, forMode: .common)
        recheckTimer = timer
    }

    private func presentError(_ error: RotationError) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Couldn't rotate the display"
        alert.informativeText = error.message
        alert.runModal()
    }
}
