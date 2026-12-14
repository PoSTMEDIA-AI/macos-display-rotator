import AppKit
import RotatorCore
import ServiceManagement

/// 메뉴바 아이콘과 메뉴. 메뉴는 열 때마다 현재 상태로 다시 만든다.
final class StatusMenuController: NSObject, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let display: DisplayService
    private let prefs: Preferences
    private let onSelectAngle: (Angle) -> Void
    private let onToggle: () -> Void
    private let hotKeyRegistered: Bool

    init(
        display: DisplayService,
        prefs: Preferences,
        hotKeyRegistered: Bool,
        onSelectAngle: @escaping (Angle) -> Void,
        onToggle: @escaping () -> Void
    ) {
        self.display = display
        self.prefs = prefs
        self.hotKeyRegistered = hotKeyRegistered
        self.onSelectAngle = onSelectAngle
        self.onToggle = onToggle
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
        refreshIcon()
    }

    func refreshIcon() {
        let symbol = RotationPolicy.iconSymbol(for: display.currentBuiltInAngle())
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Display Rotator")
        image?.isTemplate = true
        statusItem.button?.image = image
    }

    // MARK: NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let available = display.isRotationAvailable
        let current = display.currentBuiltInAngle()

        let title: String
        if !available {
            title = "Rotation unavailable (private macOS API missing)"
        } else if let current {
            title = "Built-in Display — \(current.label)"
        } else {
            title = "Built-in display not found"
        }
        let header = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        for angle in Angle.allCases {
            let item = NSMenuItem(title: angle.label, action: #selector(selectAngle(_:)), keyEquivalent: "")
            item.target = self
            item.tag = angle.rawValue
            item.indentationLevel = 1
            item.state = (angle == current) ? .on : .off
            item.isEnabled = available && current != nil
            menu.addItem(item)
        }

        let toggleTitle = hotKeyRegistered ? "Toggle Landscape / Portrait" : "Toggle Landscape / Portrait (shortcut unavailable)"
        let toggle = makeItem(toggleTitle, #selector(toggle), key: "r")
        toggle.keyEquivalentModifierMask = [.control, .option, .command]
        toggle.isEnabled = available && current != nil
        menu.addItem(toggle)

        menu.addItem(.separator())
        let reapply = makeItem("Remember & Reapply Rotation", #selector(toggleReapply))
        reapply.state = prefs.reapplyEnabled ? .on : .off
        menu.addItem(reapply)
        let login = makeItem("Launch at Login", #selector(toggleLoginItem))
        login.state = LoginItem.isEnabled ? .on : .off
        menu.addItem(login)

        menu.addItem(.separator())
        menu.addItem(makeItem("Displays Settings…", #selector(openDisplaySettings)))
        menu.addItem(makeItem("Quit DisplayRotator", #selector(quit), key: "q"))
        refreshIcon()
    }

    // MARK: Actions

    @objc private func selectAngle(_ sender: NSMenuItem) {
        guard let angle = Angle(rawValue: sender.tag) else { return }
        onSelectAngle(angle)
    }

    @objc private func toggle() {
        onToggle()
    }

    @objc private func toggleReapply() {
        prefs.reapplyEnabled.toggle()
    }

    @objc private func toggleLoginItem() {
        do {
            try LoginItem.setEnabled(!LoginItem.isEnabled)
            if LoginItem.requiresApproval {
                showAlert(
                    "Login item needs approval",
                    "Allow DisplayRotator in System Settings > General > Login Items."
                )
                SMAppService.openSystemSettingsLoginItems()
            }
        } catch {
            showAlert("Couldn't change the login item", error.localizedDescription)
        }
    }

    private func showAlert(_ title: String, _ message: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.runModal()
    }

    @objc private func openDisplaySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Displays-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func makeItem(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }
}
