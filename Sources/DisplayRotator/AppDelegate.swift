import AppKit
import RotatorCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let display = DisplayService()
    private var menuController: StatusMenuController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        menuController = StatusMenuController(display: display) { [weak self] angle in
            self?.rotate(to: angle)
        }
    }

    // 임시 흐름(Task 4에서 RotationCoordinator로 옮긴다).
    private func rotate(to target: Angle) {
        guard RotationPolicy.needsRotation(current: display.currentBuiltInAngle(), target: target) else { return }
        display.rotateBuiltIn(to: target) { [weak self] result in
            self?.menuController.refreshIcon()
            if case .failure(let error) = result { self?.presentError(error) }
        }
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
