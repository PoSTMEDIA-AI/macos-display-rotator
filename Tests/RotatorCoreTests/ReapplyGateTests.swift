import Foundation
import Testing
@testable import RotatorCore

/// #expect 매크로 안에서는 mutating 호출이 안 돼서 결과를 먼저 받는다.
private func attempt(
    _ g: inout ReapplyGate, current: Angle?, desired: Angle = .d90,
    enabled: Bool = true, pending: Bool = false, at now: Date
) -> Bool {
    g.shouldAttempt(current: current, desired: desired, enabled: enabled, confirmPending: pending, now: now)
}

@Test func gateAttemptsWhenDrifted() {
    var g = ReapplyGate()
    let result = attempt(&g, current: .d0, at: t0)
    #expect(result)
}

@Test func gateSkipsWhenMatchingDisabledPendingOrNoDisplay() {
    var g = ReapplyGate()
    let matching = attempt(&g, current: .d90, at: t0)
    let disabled = attempt(&g, current: .d0, enabled: false, at: t0)
    let pending = attempt(&g, current: .d0, pending: true, at: t0)
    let noDisplay = attempt(&g, current: nil, at: t0)
    #expect(!matching)
    #expect(!disabled)
    #expect(!pending)
    #expect(!noDisplay)
}

@Test func gateCooldownBlocksRepeatAttempts() {
    var g = ReapplyGate(cooldown: 10)
    let first = attempt(&g, current: .d0, at: t0)
    let within = attempt(&g, current: .d0, at: t0 + 3)
    let after = attempt(&g, current: .d0, at: t0 + 11)
    #expect(first)
    #expect(!within)
    #expect(after)
}

@Test func gateSkippedChecksDoNotStartCooldown() {
    var g = ReapplyGate(cooldown: 10)
    let skipped = attempt(&g, current: .d90, at: t0)
    let next = attempt(&g, current: .d0, at: t0 + 1)
    #expect(!skipped)
    #expect(next)
}
