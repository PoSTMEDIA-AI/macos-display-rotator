import AppKit
import RotatorCore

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
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "화면 회전")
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
            title = "회전 기능을 쓸 수 없음 (macOS 비공개 API 없음)"
        } else if let current {
            title = "내장 화면 — 현재 \(current.label)"
        } else {
            title = "내장 화면을 찾을 수 없음"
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

        let toggleTitle = hotKeyRegistered ? "가로↔세로 전환" : "가로↔세로 전환 (단축키 등록 실패)"
        let toggle = makeItem(toggleTitle, #selector(toggle), key: "r")
        toggle.keyEquivalentModifierMask = [.control, .option, .command]
        toggle.isEnabled = available && current != nil
        menu.addItem(toggle)

        menu.addItem(.separator())
        let reapply = makeItem("회전 상태 기억·재적용", #selector(toggleReapply))
        reapply.state = prefs.reapplyEnabled ? .on : .off
        menu.addItem(reapply)

        menu.addItem(.separator())
        menu.addItem(makeItem("디스플레이 설정 열기…", #selector(openDisplaySettings)))
        menu.addItem(makeItem("종료", #selector(quit), key: "q"))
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
