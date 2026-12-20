import Testing

@testable import IntertextCore

struct SourceTextTests {

    @Test
    func startIsOffsetZeroLineOneColumnOne() {
        #expect(SourceLocation.start == SourceLocation(utf8Offset: 0, line: 1, column: 1))
    }

    @Test
    func substringReturnsExactSlice() {
        let source = "hello world"
        var scanner = SourceScanner(source)
        let start = scanner.location
        scanner.advance(while: { $0 != " " })
        let span = scanner.span(from: start)
        #expect(source.substring(in: span) == "hello")
    }

    @Test
    func substringOfEmptySpanReturnsEmptyString() {
        let source = "hi"
        #expect(source.substring(in: SourceSpan(start: .start, end: .start)) == "")
    }

    @Test
    func substringOutOfRangeReturnsNil() {
        let source = "hi"
        let span = SourceSpan(start: .start, end: SourceLocation(utf8Offset: 100, line: 1, column: 100))
        #expect(source.substring(in: span) == nil)
    }

    @Test
    func substringWithEndBeforeStartReturnsNil() {
        let source = "hello"
        let span = SourceSpan(
            start: SourceLocation(utf8Offset: 4, line: 1, column: 5),
            end: SourceLocation(utf8Offset: 1, line: 1, column: 2)
        )
        #expect(source.substring(in: span) == nil)
    }

    @Test
    func substringMisalignedOffsetReturnsNil() {
        let source = "é"
        // utf8Offset 1 lands inside the 2-byte encoding of "é" — not a Character boundary.
        let span = SourceSpan(start: .start, end: SourceLocation(utf8Offset: 1, line: 1, column: 1))
        #expect(source.substring(in: span) == nil)
    }
}
