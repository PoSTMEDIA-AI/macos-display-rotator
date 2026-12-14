import Testing
@testable import RotatorCore

@Test func angleNormalizesDegrees() {
    #expect(Angle(degrees: 90.0) == .d90)
    #expect(Angle(degrees: -90.0) == .d270)
    #expect(Angle(degrees: 450.0) == .d90)
    #expect(Angle(degrees: 89.6) == .d90)
    #expect(Angle(degrees: 45.0) == nil)
}

@Test func angleLabelAndPortrait() {
    #expect(Angle.d270.label == "270°")
    #expect(Angle.d90.isPortrait && Angle.d270.isPortrait)
    #expect(!Angle.d0.isPortrait && !Angle.d180.isPortrait)
}

@Test func toggleGoesToLastPortraitFromLandscape() {
    #expect(RotationPolicy.toggleTarget(current: .d0, lastPortrait: .d270) == .d270)
    #expect(RotationPolicy.toggleTarget(current: .d0, lastPortrait: .d180) == .d90)
}

@Test func toggleReturnsToZeroFromAnyRotation() {
    #expect(RotationPolicy.toggleTarget(current: .d90, lastPortrait: .d90) == .d0)
    #expect(RotationPolicy.toggleTarget(current: .d180, lastPortrait: .d90) == .d0)
}

@Test func iconSymbolByOrientation() {
    #expect(RotationPolicy.iconSymbol(for: .d0) == "rectangle")
    #expect(RotationPolicy.iconSymbol(for: .d180) == "rectangle")
    #expect(RotationPolicy.iconSymbol(for: .d90) == "rectangle.portrait")
    #expect(RotationPolicy.iconSymbol(for: nil) == "rectangle.dashed")
}

@Test func sameAngleOrMissingDisplayNeedsNoRotation() {
    #expect(!RotationPolicy.needsRotation(current: .d90, target: .d90))
    #expect(!RotationPolicy.needsRotation(current: nil, target: .d90))
    #expect(RotationPolicy.needsRotation(current: .d0, target: .d90))
}

// M3: CGDisplayRotation이 이상한 값을 돌려줘도 강제 종료하지 않는다.
@Test func angleRejectsNonFiniteDegrees() {
    #expect(Angle(degrees: .nan) == nil)
    #expect(Angle(degrees: .infinity) == nil)
    #expect(Angle(degrees: -.infinity) == nil)
}
