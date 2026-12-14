import AppKit
import RotatorCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let display = DisplayService()
    private let prefs = Preferences()
    private var coordinator: RotationCoordinator!
    private var menuController: StatusMenuController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        coordinator = RotationCoordinator(display: display, prefs: prefs) { [weak self] in
            self?.menuController?.refreshIcon()
        }
        menuController = StatusMenuController(display: display) { [weak self] angle in
            self?.coordinator.rotateFromMenu(to: angle)
        }
    }
}
