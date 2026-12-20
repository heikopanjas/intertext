import Testing

@testable import IntertextStyle

struct BlockStyleTests {

    @Test
    func defaultsToZero() {
        let style = BlockStyle()
        #expect(style.marginBefore == 0)
        #expect(style.marginAfter == 0)
        #expect(style.indent == 0)
    }

    @Test
    func explicitValuesAreRetained() {
        let style = BlockStyle(marginBefore: 4, marginAfter: 8, indent: 2)
        #expect(style.marginBefore == 4)
        #expect(style.marginAfter == 8)
        #expect(style.indent == 2)
    }

    @Test
    func equatable() {
        #expect(BlockStyle() == BlockStyle())
        #expect(BlockStyle(marginBefore: 1) != BlockStyle())
    }
}
