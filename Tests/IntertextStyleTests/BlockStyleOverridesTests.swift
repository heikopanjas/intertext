import Testing

@testable import IntertextStyle

struct BlockStyleOverridesTests {

    private let base = BlockStyle(marginBefore: 1, marginAfter: 2, indent: 3)

    @Test
    func defaultsToNoOverrides() {
        let overrides = BlockStyleOverrides()
        #expect(overrides.marginBefore == nil)
        #expect(overrides.marginAfter == nil)
        #expect(overrides.indent == nil)
    }

    @Test
    func emptyOverridesKeepTheBase() {
        #expect(BlockStyleOverrides().applied(to: self.base) == self.base)
    }

    @Test
    func setPropertiesReplaceTheBase() {
        let overrides = BlockStyleOverrides(marginBefore: 10, marginAfter: 20, indent: 30)
        #expect(overrides.applied(to: self.base) == BlockStyle(marginBefore: 10, marginAfter: 20, indent: 30))
    }

    @Test
    func laterSetPropertiesWin() {
        let earlier = BlockStyleOverrides(marginBefore: 1, marginAfter: 2, indent: 3)
        let later = BlockStyleOverrides(marginBefore: 10, marginAfter: 20, indent: 30)
        #expect(earlier.merging(later) == later)
    }

    @Test
    func earlierPropertiesSurviveWhenLaterLeavesThemUnset() {
        let earlier = BlockStyleOverrides(marginBefore: 1, marginAfter: 2, indent: 3)
        #expect(earlier.merging(BlockStyleOverrides()) == earlier)
    }
}
