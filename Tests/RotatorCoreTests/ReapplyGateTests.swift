import Foundation
import Testing
@testable import RotatorCore

/// #expect 매크로 안에서는 mutating 호출이 안 돼서 결과를 먼저 받는다.
private func check(
    _ g: inout ReapplyGate, current: Angle?, desired: Angle = .d90,
    enabled: Bool = true, blocked: Bool = false, trigger: ReapplyTrigger = .event, at now: Date
) -> ReapplyDecision {
    g.evaluate(current: current, desired: desired, enabled: enabled, blocked: blocked, trigger: trigger, now: now)
}

@Test func gateAttemptsWhenDrifted() {
    var g = ReapplyGate()
    let result = check(&g, current: .d0, at: t0)
    #expect(result == .attempt)
}

@Test func gateSkipsWhenMatchingDisabledOrNoDisplay() {
    var g = ReapplyGate()
    let matching = check(&g, current: .d90, at: t0)
    let disabled = check(&g, current: .d0, enabled: false, at: t0)
    let noDisplay = check(&g, current: nil, at: t0)
    #expect(matching == .skip)
    #expect(disabled == .skip)
    #expect(noDisplay == .skip)
}

// I1(c): 확인창이나 다른 회전이 진행 중일 때 들어온 이벤트를 버리지 않고, 끝난 뒤 다시 확인한다.
@Test func gateDefersWhileBlockedThenRechecks() {
    var g = ReapplyGate()
    let blocked = check(&g, current: .d0, blocked: true, at: t0)
    #expect(blocked == .deferred)
    let pending = g.takePendingRecheck()
    #expect(pending)
    let again = g.takePendingRecheck()
    #expect(!again)
    let recheck = check(&g, current: .d0, trigger: .recheck, at: t0 + 1)
    #expect(recheck == .attempt)
}

@Test func gateSkipClearsPendingRecheck() {
    var g = ReapplyGate()
    _ = check(&g, current: .d0, blocked: true, at: t0)
    _ = check(&g, current: .d90, at: t0 + 1)
    let pending = g.takePendingRecheck()
    #expect(!pending)
}

// I1(a,b): 쿨다운 중 들어온 실제 해제 이벤트는 버리지 않고, 쿨다운이 끝난 뒤 다시 확인하도록 알린다.
// 쿨다운은 시도가 '끝난' 시각부터 잰다(M1).
@Test func gateCooldownFromFinishSchedulesRetry() {
    var g = ReapplyGate(cooldown: 10)
    let first = check(&g, current: .d0, at: t0)
    #expect(first == .attempt)
    g.attemptFinished(succeeded: true, now: t0 + 1)
    let within = check(&g, current: .d0, at: t0 + 5)
    #expect(within == .retry(after: 6))
    let later = check(&g, current: .d0, trigger: .recheck, at: t0 + 11)
    #expect(later == .attempt)
}

// Review Focus 3: 실패한 뒤에는 내부 재확인으로 다시 시도하지 않는다. 새 외부 이벤트만 다시 시도할 수 있다.
@Test func gateFailedAttemptBlocksRechecksButNotEvents() {
    var g = ReapplyGate(cooldown: 10)
    _ = check(&g, current: .d0, at: t0)
    g.attemptFinished(succeeded: false, now: t0 + 10)
    let recheck = check(&g, current: .d0, trigger: .recheck, at: t0 + 25)
    #expect(recheck == .skip)
    let event = check(&g, current: .d0, trigger: .event, at: t0 + 25)
    #expect(event == .attempt)
}

// Review Focus 3: macOS가 계속 회전을 풀어도 60초에 3번까지만 시도한다.
@Test func gateCapsAttemptsPerWindow() {
    var g = ReapplyGate(cooldown: 10, maxAttempts: 3, window: 60)
    for offset in [0.0, 11, 22] {
        let decision = check(&g, current: .d0, at: t0 + offset)
        #expect(decision == .attempt)
        g.attemptFinished(succeeded: true, now: t0 + offset)
    }
    let capped = check(&g, current: .d0, at: t0 + 33)
    #expect(capped == .skip)
    let afterWindow = check(&g, current: .d0, at: t0 + 71)
    #expect(afterWindow == .attempt)
}
