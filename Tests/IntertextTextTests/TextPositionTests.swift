import IntertextCore
import Testing

@testable import IntertextText

/// Conversions between offsets, `SourceLocation`s, and LSP positions.
struct TextPositionTests {

    @Test
    func columnsCountGraphemeClusters() {
        // "e" + U+0301 is one cluster of three bytes.
        let snapshot = TextSnapshot("e\u{301}x\ny")
        #expect(snapshot.location(at: 3) == SourceLocation(utf8Offset: 3, line: 1, column: 2))
        #expect(snapshot.location(at: 1) == nil)
        #expect(snapshot.location(at: 5) == SourceLocation(utf8Offset: 5, line: 2, column: 1))
        #expect(snapshot.location(at: 6) == SourceLocation(utf8Offset: 6, line: 2, column: 2))
        #expect(snapshot.location(at: 7) == nil)
        #expect(snapshot.offset(of: SourceLocation(utf8Offset: 3, line: 1, column: 2)) == 3)
        #expect(snapshot.offset(of: SourceLocation(utf8Offset: 3, line: 1, column: 3)) == nil)
    }

    @Test
    func externalPositionsMayFallInsideAGraphemeCluster() {
        let snapshot = TextSnapshot("e\u{301}x")
        #expect(snapshot.position(at: 1) == TextPosition(line: 0, character: 1))
        #expect(snapshot.offset(of: TextPosition(line: 0, character: 1)) == 1)
        #expect(snapshot.offset(of: TextPosition(line: 0, character: 2), encoding: .utf8) == nil)
    }

    @Test
    func utf16CountsSurrogatePairs() {
        // 👍 is four UTF-8 bytes and two UTF-16 code units.
        let snapshot = TextSnapshot("a👍b\r\nc")
        #expect(snapshot.position(at: 5) == TextPosition(line: 0, character: 3))
        #expect(snapshot.position(at: 5, encoding: .utf8) == TextPosition(line: 0, character: 5))
        #expect(snapshot.offset(of: TextPosition(line: 0, character: 3)) == 5)
        #expect(snapshot.offset(of: TextPosition(line: 0, character: 2)) == nil)
        #expect(snapshot.position(at: 2) == nil)
    }

    @Test
    func positionsPastTheLineEndMeanTheEndOfItsContent() {
        let snapshot = TextSnapshot("ab\r\ncd")
        #expect(snapshot.offset(of: TextPosition(line: 0, character: 99)) == 2)
        #expect(snapshot.offset(of: TextPosition(line: 0, character: 99), encoding: .utf8) == 2)
        #expect(snapshot.offset(of: TextPosition(line: 1, character: 2)) == 6)
        #expect(snapshot.position(at: 3) == nil)
    }

    /// A client may ask for the end of a line with the largest number there is.
    @Test(arguments: [PositionEncoding.utf8, .utf16])
    func theLargestPositionsAreClampedToo(encoding: PositionEncoding) {
        let snapshot = TextSnapshot("\u{1F600}\na\u{1F600}b\r\nc")
        for (line, end) in [(0, 4), (1, 11), (2, 14)] {
            #expect(snapshot.offset(of: TextPosition(line: line, character: .max), encoding: encoding) == end)
            #expect(snapshot.offset(of: TextPosition(line: line, character: 20), encoding: encoding) == end)
            #expect(snapshot.offset(of: TextPosition(line: line, character: -1), encoding: encoding) == nil)
            #expect(snapshot.offset(of: TextPosition(line: line, character: .min), encoding: encoding) == nil)
        }
        // The second line's emoji starts after one unit, so the next one is inside it.
        #expect(snapshot.offset(of: TextPosition(line: 1, character: 2), encoding: encoding) == nil)
        #expect(snapshot.offset(of: TextPosition(line: .max, character: .max), encoding: encoding) == nil)
    }

    @Test(arguments: [TextPosition(line: 2, character: 0), TextPosition(line: -1, character: 0), TextPosition(line: 0, character: -1)])
    func positionsOutsideTheTextAreRejected(position: TextPosition) {
        #expect(TextSnapshot("ab\ncd").offset(of: position) == nil)
    }

    @Test
    func endOfFile() {
        let snapshot = TextSnapshot("ab\n")
        #expect(snapshot.position(at: 3) == TextPosition(line: 1, character: 0))
        #expect(snapshot.offset(of: TextPosition(line: 1, character: 0)) == 3)
        #expect(snapshot.location(at: 3) == SourceLocation(utf8Offset: 3, line: 2, column: 1))
        #expect(snapshot.position(at: 4) == nil)
    }
}
