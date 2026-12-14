import AppKit
import RotatorCore

/// 회전 후 "Keep / Revert" 확인창. 시간이 다 되면 되돌린다.
enum ConfirmPanel {
    static func run(previous: Angle, seconds: Int = 15) -> ConfirmOutcome {
        NSApp.activate(ignoringOtherApps: true)
        var countdown = ConfirmCountdown(previous: previous, seconds: seconds)

        let alert = NSAlert()
        alert.messageText = "Keep this display rotation?"
        alert.informativeText = countdown.message
        alert.addButton(withTitle: "Keep")
        let revertButton = alert.addButton(withTitle: "Revert")
        revertButton.keyEquivalent = "\u{1b}"

        // runModal 동안에는 .modalPanel 모드로 런루프가 돈다.
        let timer = Timer(timeInterval: 1, repeats: true) { timer in
            if countdown.tick() == .revert {
                timer.invalidate()
                NSApp.abortModal()
            } else {
                alert.informativeText = countdown.message
            }
        }
        RunLoop.main.add(timer, forMode: .modalPanel)

        let response = alert.runModal()
        timer.invalidate()
        return response == .alertFirstButtonReturn ? .keep : .revert
    }
}
