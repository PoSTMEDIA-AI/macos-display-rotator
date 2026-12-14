import Testing
@testable import RotatorCore

@Test func preferencesDefaults() {
    let p = Preferences(defaults: freshDefaults())
    #expect(p.desiredAngle == .d0)
    #expect(p.lastPortraitAngle == .d90)
    #expect(p.reapplyEnabled)
}

@Test func recordKeptPortraitUpdatesBoth() {
    let d = freshDefaults()
    let p = Preferences(defaults: d)
    p.recordKept(.d270)
    let reloaded = Preferences(defaults: d)
    #expect(reloaded.desiredAngle == .d270)
    #expect(reloaded.lastPortraitAngle == .d270)
}

@Test func recordKeptLandscapeKeepsLastPortrait() {
    let p = Preferences(defaults: freshDefaults())
    p.recordKept(.d270)
    p.recordKept(.d0)
    #expect(p.desiredAngle == .d0)
    #expect(p.lastPortraitAngle == .d270)
}
