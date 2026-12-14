public enum ConfirmOutcome: Sendable {
    case keep
    case revert
}

/// 회전 후 확인창의 카운트다운 상태.
public struct ConfirmCountdown {
    public let previous: Angle
    public private(set) var remaining: Int

    public init(previous: Angle, seconds: Int = 15) {
        self.previous = previous
        self.remaining = seconds
    }

    /// 1초가 지났을 때 부른다. 0이 되면 .revert.
    public mutating func tick() -> ConfirmOutcome? {
        remaining = max(remaining - 1, 0)
        return remaining == 0 ? .revert : nil
    }

    public var message: String {
        "Reverting to \(previous.label) in \(remaining) \(remaining == 1 ? "second" : "seconds")."
    }
}
