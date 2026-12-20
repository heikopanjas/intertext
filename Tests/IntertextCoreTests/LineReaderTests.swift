import Testing

@testable import IntertextCore

struct LineReaderTests {

    @Test
    func peekAdvanceAndSeekNavigateLines() {
        var reader = LineReader("a\nb\nc")
        #expect(reader.peek()?.text == "a")
        #expect(reader.peek(1)?.text == "b")
        #expect(reader.advance()?.text == "a")
        #expect(reader.peek()?.text == "b")
        reader.seek(to: 2)
        #expect(reader.peek()?.text == "c")
        #expect(reader.isAtEnd == false)
        reader.advance()
        #expect(reader.isAtEnd == true)
        #expect(reader.peek() == nil)
        #expect(reader.advance() == nil)
    }

    @Test
    func peekOutOfRangeReturnsNil() {
        var reader = LineReader("a")
        #expect(reader.peek(-1) == nil)
        #expect(reader.peek(1) == nil)
    }

    @Test
    func furthestRemembersTheDeepestLookahead() {
        var reader = LineReader("a\nb\nc", startingAt: SourceLocation(utf8Offset: 10, line: 3, column: 1))
        #expect(reader.furthest == -1)
        _ = reader.peek(2)
        _ = reader.peek()
        #expect(reader.furthest == 2)
        reader.advance()
        reader.markFurthest()
        #expect(reader.furthest == 1)
        _ = reader.peek(5)
        #expect(reader.furthest == 6)
        #expect(reader.lines.first?.span.start == SourceLocation(utf8Offset: 10, line: 3, column: 1))
        #expect(LineReader("", startingAt: SourceLocation(utf8Offset: 4, line: 2, column: 1)).endLocation == SourceLocation(utf8Offset: 4, line: 2, column: 1))
    }

    @Test
    func locationTracksCurrentLineStart() {
        var reader = LineReader("ab\ncd")
        #expect(reader.location == .start)
        reader.advance()
        #expect(reader.location.line == 2)
    }

    @Test
    func endLocationIsFinalLineEnd() {
        let reader = LineReader("ab\ncd")
        #expect(reader.endLocation.utf8Offset == 5)
    }

    @Test
    func locationAtEndFallsBackToEndLocation() {
        var reader = LineReader("ab")
        reader.advance()
        #expect(reader.location == reader.endLocation)
    }

    @Test
    func emptySourceReaderIsImmediatelyAtEnd() {
        let reader = LineReader("")
        #expect(reader.isAtEnd == true)
        #expect(reader.location == .start)
        #expect(reader.endLocation == .start)
    }

    @Test
    func initFromPreSplitLinesMatchesSourceInit() {
        let lines = SourceLine.split("a\nb")
        let reader = LineReader(lines: lines)
        #expect(reader.lines == lines)
        #expect(reader.position == 0)
    }
}
