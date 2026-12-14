import Foundation

/// 재적용 판단을 부른 원인.
public enum ReapplyTrigger: Sendable {
    /// 화면 구성 변경이나 잠자기 해제 같은 외부 이벤트
    case event
    /// 앱이 스스로 다시 확인하는 경우(진행 중이던 회전이 끝난 뒤, 쿨다운이 끝난 뒤)
    case recheck
}

public enum ReapplyDecision: Equatable, Sendable {
    /// 지금 저장된 각도로 다시 돌린다.
    case attempt
    /// 아무것도 하지 않는다.
    case skip
    /// 다른 회전이나 확인창 때문에 미룬다. 끝난 뒤 takePendingRecheck()로 다시 확인한다.
    case deferred
    /// 쿨다운 중이다. 이 시간이 지난 뒤 .recheck로 다시 확인한다.
    case retry(after: TimeInterval)
}

/// 회전 상태 재적용 여부를 판단한다.
/// - 들어온 해제 이벤트는 버리지 않는다. 바쁘면 미루고, 쿨다운 중이면 끝난 뒤 다시 확인하게 한다.
/// - 반복을 막는다. 쿨다운은 시도가 끝난 시각부터 재고, 실패한 뒤에는 내부 재확인으로 다시 시도하지 않으며,
///   window 동안 maxAttempts번까지만 시도한다.
public struct ReapplyGate {
    public let cooldown: TimeInterval
    public let maxAttempts: Int
    public let window: TimeInterval

    private var lastFinished: Date?
    private var lastAttemptFailed = false
    private var pendingRecheck = false
    private var attemptTimes: [Date] = []

    public init(cooldown: TimeInterval = 10, maxAttempts: Int = 3, window: TimeInterval = 60) {
        self.cooldown = cooldown
        self.maxAttempts = maxAttempts
        self.window = window
    }

    public mutating func evaluate(
        current: Angle?, desired: Angle, enabled: Bool, blocked: Bool, trigger: ReapplyTrigger, now: Date
    ) -> ReapplyDecision {
        guard enabled, let current, current != desired else {
            pendingRecheck = false
            return .skip
        }
        if trigger == .recheck && lastAttemptFailed {
            pendingRecheck = false
            return .skip
        }
        if blocked {
            pendingRecheck = true
            return .deferred
        }
        if let lastFinished {
            let elapsed = now.timeIntervalSince(lastFinished)
            if elapsed < cooldown { return .retry(after: cooldown - elapsed) }
        }
        let window = self.window
        attemptTimes.removeAll { now.timeIntervalSince($0) >= window }
        guard attemptTimes.count < maxAttempts else {
            pendingRecheck = false
            return .skip
        }
        pendingRecheck = false
        attemptTimes.append(now)
        return .attempt
    }

    public mutating func attemptFinished(succeeded: Bool, now: Date) {
        lastFinished = now
        lastAttemptFailed = !succeeded
    }

    /// 미뤄둔 재확인이 있으면 true를 돌려주고 지운다.
    public mutating func takePendingRecheck() -> Bool {
        defer { pendingRecheck = false }
        return pendingRecheck
    }
}
