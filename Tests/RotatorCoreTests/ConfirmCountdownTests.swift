import Testing
@testable import RotatorCore

@Test func countdownFifteenThenReverts() {
    var c = ConfirmCountdown(previous: .d0)
    #expect(c.remaining == 15)
    #expect(c.message == "Reverting to 0° in 15 seconds.")
    for _ in 0..<14 {
        let outcome = c.tick()
        #expect(outcome == nil)
    }
    #expect(c.remaining == 1)
    #expect(c.message == "Reverting to 0° in 1 second.")
    let last = c.tick()
    #expect(last == .revert)
    #expect(c.remaining == 0)
}
