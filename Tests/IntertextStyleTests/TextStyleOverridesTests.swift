import Testing

@testable import IntertextStyle

struct TextStyleOverridesTests {

    private let base = TextStyle(fontFamily: "Iowan", fontSize: 15, fontWeight: .regular, lineHeight: .multiple(1.2), tracking: 0)

    @Test
    func defaultsToNoOverrides() {
        let overrides = TextStyleOverrides()
        #expect(overrides.fontFamily == nil)
        #expect(overrides.fontSize == nil)
        #expect(overrides.fontWeight == nil)
        #expect(overrides.lineHeight == nil)
        #expect(overrides.tracking == nil)
    }

    @Test
    func emptyOverridesKeepTheBase() {
        #expect(TextStyleOverrides().applied(to: self.base) == self.base)
    }

    @Test
    func setPropertiesReplaceTheBase() {
        let overrides = TextStyleOverrides(fontFamily: "Georgia", fontSize: 28, fontWeight: .bold, lineHeight: .fixed(30), tracking: 0.5)
        let expected = TextStyle(fontFamily: "Georgia", fontSize: 28, fontWeight: .bold, lineHeight: .fixed(30), tracking: 0.5)
        #expect(overrides.applied(to: self.base) == expected)
    }

    @Test
    func laterSetPropertiesWin() {
        let earlier = TextStyleOverrides(fontFamily: "Iowan", fontSize: 15, fontWeight: .regular, lineHeight: .multiple(1), tracking: 0)
        let later = TextStyleOverrides(fontFamily: "Georgia", fontSize: 28, fontWeight: .bold, lineHeight: .fixed(30), tracking: 0.5)
        #expect(earlier.merging(later) == later)
    }

    @Test
    func earlierPropertiesSurviveWhenLaterLeavesThemUnset() {
        let earlier = TextStyleOverrides(fontFamily: "Iowan", fontSize: 15, fontWeight: .regular, lineHeight: .multiple(1), tracking: 0)
        #expect(earlier.merging(TextStyleOverrides()) == earlier)
    }
}
