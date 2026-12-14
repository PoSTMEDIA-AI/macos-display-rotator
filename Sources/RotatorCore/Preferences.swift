import Foundation

/// UserDefaults에 저장하는 앱 설정.
public final class Preferences {
    private enum Key {
        static let desiredAngle = "desiredAngle"
        static let lastPortraitAngle = "lastPortraitAngle"
        static let reapplyEnabled = "reapplyEnabled"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// 마지막으로 유지한 각도. 재적용 기능이 이 값으로 되돌린다.
    public var desiredAngle: Angle {
        get { angle(forKey: Key.desiredAngle) ?? .d0 }
        set { defaults.set(newValue.rawValue, forKey: Key.desiredAngle) }
    }

    /// 단축키 토글이 쓰는 마지막 세로 각도(90° 또는 270°).
    public var lastPortraitAngle: Angle {
        get { angle(forKey: Key.lastPortraitAngle) ?? .d90 }
        set { defaults.set(newValue.rawValue, forKey: Key.lastPortraitAngle) }
    }

    public var reapplyEnabled: Bool {
        get { defaults.object(forKey: Key.reapplyEnabled) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Key.reapplyEnabled) }
    }

    /// 사용자가 유지하기로 한 각도를 기록한다.
    public func recordKept(_ angle: Angle) {
        desiredAngle = angle
        if angle.isPortrait { lastPortraitAngle = angle }
    }

    private func angle(forKey key: String) -> Angle? {
        guard let raw = defaults.object(forKey: key) as? Int else { return nil }
        return Angle(rawValue: raw)
    }
}
