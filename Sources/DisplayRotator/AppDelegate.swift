import AppKit
import RotatorCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let display = DisplayService()
    private let prefs = Preferences()
    private var coordinator: RotationCoordinator!
    private var menuController: StatusMenuController!
    private var hotKey: HotKey?
    private var reapplyMonitor: ReapplyMonitor?

    func applicationDidFinishLaunching(_ notification: Notification) {
        coordinator = RotationCoordinator(display: display, prefs: prefs) { [weak self] in
            self?.menuController?.refreshIcon()
        }
        hotKey = HotKey { [weak self] in
            self?.coordinator.toggleFromHotKey()
        }
        menuController = StatusMenuController(
            display: display,
            prefs: prefs,
            hotKeyRegistered: hotKey != nil,
            onSelectAngle: { [weak self] angle in self?.coordinator.rotateFromMenu(to: angle) },
            onToggle: { [weak self] in self?.coordinator.toggleFromHotKey() }
        )

        let monitor = ReapplyMonitor { [weak self] in
            self?.coordinator.reapplyIfNeeded()
            self?.menuController.refreshIcon()
        }
        monitor.start()
        reapplyMonitor = monitor
        coordinator.reapplyIfNeeded()
    }
}
