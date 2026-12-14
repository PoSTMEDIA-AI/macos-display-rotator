import Testing
@testable import RotatorCore

@Test func countdownFifteenThenReverts() {
    var c = ConfirmCountdown(previous: .d0)
    #expect(c.remaining == 15)
    #expect(c.message == "15초 후 0°로 되돌립니다.")
    for _ in 0..<14 {
        let outcome = c.tick()
        #expect(outcome == nil)
    }
    #expect(c.remaining == 1)
    let last = c.tick()
    #expect(last == .revert)
    #expect(c.remaining == 0)
}
