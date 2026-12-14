/// 화면과 무관한 회전 결정 규칙.
public enum RotationPolicy {
    /// 단축키 토글: 가로(0°)면 마지막 세로 각도로, 그 밖의 각도면 0°로.
    public static func toggleTarget(current: Angle, lastPortrait: Angle) -> Angle {
        guard current == .d0 else { return .d0 }
        return lastPortrait.isPortrait ? lastPortrait : .d90
    }

    /// 메뉴바 아이콘 SF Symbol 이름. nil은 내장 화면을 찾지 못한 상태.
    public static func iconSymbol(for angle: Angle?) -> String {
        guard let angle else { return "rectangle.dashed" }
        return angle.isPortrait ? "rectangle.portrait" : "rectangle"
    }

    /// 현재 각도를 알고 있고 목표와 다를 때만 회전한다.
    public static func needsRotation(current: Angle?, target: Angle) -> Bool {
        guard let current else { return false }
        return current != target
    }
}
