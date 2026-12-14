import AppKit
import RotatorCore

/// 회전 후 "유지 / 되돌리기" 확인창. 시간이 다 되면 되돌린다.
enum ConfirmPanel {
    static func run(previous: Angle, seconds: Int = 15) -> ConfirmOutcome {
        NSApp.activate(ignoringOtherApps: true)
        var countdown = ConfirmCountdown(previous: previous, seconds: seconds)

        let alert = NSAlert()
        alert.messageText = "화면 회전을 유지할까요?"
        alert.informativeText = countdown.message
        alert.addButton(withTitle: "유지")
        let revertButton = alert.addButton(withTitle: "되돌리기")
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
