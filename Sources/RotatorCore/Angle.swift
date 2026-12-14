import Foundation

/// 화면 회전 각도. 시계 방향 기준(CGDisplayRotation과 같다).
public enum Angle: Int, CaseIterable, Sendable {
    case d0 = 0
    case d90 = 90
    case d180 = 180
    case d270 = 270

    /// CGDisplayRotation이 돌려주는 Double 각도를 0/90/180/270으로 정규화한다.
    /// 90의 배수가 아니거나 유한한 값이 아니면 nil.
    public init?(degrees: Double) {
        guard degrees.isFinite else { return nil }
        let rounded = Int(degrees.rounded())
        let normalized = ((rounded % 360) + 360) % 360
        self.init(rawValue: normalized)
    }

    public var isPortrait: Bool { self == .d90 || self == .d270 }

    public var label: String { "\(rawValue)°" }
}
