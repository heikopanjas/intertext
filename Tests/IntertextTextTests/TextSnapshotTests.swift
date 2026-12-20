import IntertextCore
import Testing

@testable import IntertextText

/// Round trips, line structure, and rejected input for `TextSnapshot`.
struct TextSnapshotTests {

    @Test(arguments: ["", "no final newline", "ends\n", "crlf\r\nmixed\rold mac\n", "naïve 👍🏽 日本\r\n", "\n\n\r\r\n"])
    func roundTrips(text: String) {
        let snapshot = TextSnapshot(text, chunkLimit: 8)
        #expect(snapshot.string == text)
        #expect(snapshot.utf16Count == text.utf16.count)
        #expect(TextSnapshot(text).string == text)
    }

    @Test
    func emptyTextHasOneEmptyLine() {
        let snapshot = TextSnapshot()
        #expect(snapshot.utf8Count == 0)
        #expect(snapshot.lineCount == 1)
        #expect(snapshot.line(at: 0) == TextLine(index: 0, range: 0 ..< 0, fullRange: 0 ..< 0))
        #expect(snapshot.line(at: 1) == nil)
        #expect(snapshot.line(at: -1) == nil)
        #expect(snapshot.location(at: 0) == .start)
    }

    @Test
    func crlfSplitAcrossChunks() {
        // With 8-byte chunks, the CR ends the first chunk and the LF starts the second.
        let snapshot = TextSnapshot("abcdefg\r\nijklmno", chunkLimit: 8)
        #expect(snapshot.root?.left?.chunk.metrics.endsWithCR == true)
        #expect(snapshot.lineCount == 2)
        #expect(snapshot.line(at: 0) == TextLine(index: 0, range: 0 ..< 7, fullRange: 0 ..< 9))
        #expect(snapshot.lineIndex(at: 8) == 0)
        #expect(snapshot.lineIndex(at: 9) == 1)
        #expect(snapshot.location(at: 8) == nil)
        #expect(snapshot.lineTerminator == "\r\n")
    }

    @Test
    func editsCanSplitAndRejoinACRLF() throws {
        let snapshot = TextSnapshot("a\r\nb")
        let split = try #require(snapshot.replacing(2 ..< 2, with: "x"))
        #expect(split.lineCount == 3)
        #expect(split.line(at: 1) == TextLine(index: 1, range: 2 ..< 3, fullRange: 2 ..< 4))
        let rejoined = try #require(split.replacing(2 ..< 3, with: ""))
        #expect(rejoined.lineCount == 2)
        #expect(snapshot.string == "a\r\nb")
    }

    @Test(arguments: [("abc", "\n"), ("a\r\nb\n", "\r\n"), ("a\rb\n", "\r"), ("a\nb\r\n", "\n")])
    func newBreaksUseTheFirstTerminator(text: String, terminator: String) {
        #expect(TextSnapshot(text).lineTerminator == terminator)
    }

    @Test
    func linesWithAndWithoutAFinalNewline() {
        #expect(TextSnapshot("a\nb").line(at: 1) == TextLine(index: 1, range: 2 ..< 3, fullRange: 2 ..< 3))
        #expect(TextSnapshot("a\n").line(at: 1) == TextLine(index: 1, range: 2 ..< 2, fullRange: 2 ..< 2))
    }

    @Test(arguments: [(-1 ..< 0, false), (0 ..< 4, false), (1 ..< 2, false), (0 ..< 2, true)])
    func rangesMustNameScalarBoundariesInsideTheText(range: Range<Int>, valid: Bool) {
        // "é" is two bytes: offset 1 splits it, and the text ends at 3.
        let snapshot = TextSnapshot("éx")
        #expect((snapshot.text(in: range) != nil) == valid)
        #expect((snapshot.replacing(range, with: "y") != nil) == valid)
    }

    @Test
    func textInRange() {
        #expect(TextSnapshot("héllo", chunkLimit: 8).text(in: 1 ..< 3) == "é")
    }

    @Test
    func lineIndexOutsideTheText() {
        let snapshot = TextSnapshot("ab")
        #expect(snapshot.lineIndex(at: -1) == nil)
        #expect(snapshot.lineIndex(at: 3) == nil)
        #expect(snapshot.lineIndex(at: 2) == 0)
    }

    @Test
    func sourceEditsNeedExactLocations() throws {
        let snapshot = TextSnapshot("ab\ncd")
        let start = SourceLocation(utf8Offset: 3, line: 2, column: 1)
        let end = SourceLocation(utf8Offset: 4, line: 2, column: 2)
        let edited = try #require(snapshot.applying(SourceEdit(range: SourceSpan(start: start, end: end), replacement: "X")))
        #expect(edited.string == "ab\nXd")
        let stale = SourceLocation(utf8Offset: 3, line: 1, column: 4)
        #expect(snapshot.applying(SourceEdit(range: SourceSpan(start: stale, end: end), replacement: "X")) == nil)
        #expect(snapshot.range(of: SourceSpan(start: end, end: start)) == nil)
        #expect(snapshot.range(of: SourceSpan(start: start, end: stale)) == nil)
    }
}
