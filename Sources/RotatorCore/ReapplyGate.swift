import Foundation

/// 회전 상태 재적용 여부를 판단한다. 실제로 시도한 뒤에는 cooldown 동안
/// 다시 시도하지 않아서, 우리가 만든 화면 변경 이벤트나 실패 때문에 반복되지 않는다.
public struct ReapplyGate {
    public let cooldown: TimeInterval
    private var lastAttempt: Date?

    public init(cooldown: TimeInterval = 10) {
        self.cooldown = cooldown
    }

    public mutating func shouldAttempt(
        current: Angle?, desired: Angle, enabled: Bool, confirmPending: Bool, now: Date
    ) -> Bool {
        guard enabled, !confirmPending, let current, current != desired else { return false }
        if let lastAttempt, now.timeIntervalSince(lastAttempt) < cooldown { return false }
        lastAttempt = now
        return true
    }
}
