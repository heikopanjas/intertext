import Testing

@testable import IntertextCore

struct SourceScannerTests {

    @Test
    func isLineTerminatorRecognizesOnlyLFCRCRLF() {
        #expect(Character("\n").isLineTerminator == true)
        #expect(Character("\r").isLineTerminator == true)
        #expect(Character("\r\n").isLineTerminator == true)
        #expect(Character("a").isLineTerminator == false)
        // Vertical tab: Character.isNewline matches it, but it is not a line terminator here.
        #expect(Character("\u{0B}").isLineTerminator == false)
    }

    @Test(arguments: ["\n", "\r\n", "\r"])
    func advanceOverTerminatorIncrementsLineResetsColumn(terminator: String) {
        var scanner = SourceScanner("a" + terminator + "b")
        scanner.advance()
        scanner.advance()
        #expect(scanner.location.line == 2)
        #expect(scanner.location.column == 1)
    }

    @Test
    func advanceTracksUTF8ByteWidthForNonASCII() {
        var scanner = SourceScanner("é")
        scanner.advance()
        #expect(scanner.location.utf8Offset == 2)
    }

    @Test
    func advanceTracksUTF8ByteWidthForMultiScalarEmoji() {
        var scanner = SourceScanner("\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}")
        scanner.advance()
        #expect(scanner.location.utf8Offset == 18)
    }

    @Test
    func columnCountsGraphemesNotBytes() {
        var scanner = SourceScanner("é b")
        scanner.advance()
        #expect(scanner.location.column == 2)
    }

    @Test
    func currentIsNilAtEnd() {
        var scanner = SourceScanner("")
        #expect(scanner.isAtEnd == true)
        #expect(scanner.current == nil)
        #expect(scanner.advance() == nil)
    }

    @Test
    func peekDoesNotAdvance() {
        let scanner = SourceScanner("ab")
        #expect(scanner.peek() == "a")
        #expect(scanner.peek(1) == "b")
        #expect(scanner.peek(2) == nil)
        #expect(scanner.current == "a")
    }

    @Test
    func peekNegativeOffsetReturnsNil() {
        let scanner = SourceScanner("ab")
        #expect(scanner.peek(-1) == nil)
    }

    @Test
    func peekOffsetPastEndExhaustedDuringWalkReturnsNil() {
        // offset (3) exceeds the source length (2) by more than one, so the
        // walk itself runs out of characters before `remaining` reaches 0 —
        // a different code path than landing exactly at `remaining == 0`.
        let scanner = SourceScanner("ab")
        #expect(scanner.peek(3) == nil)
    }

    @Test
    func advanceWhilePredicateCollectsMatchingRun() {
        var scanner = SourceScanner("aaab")
        let run = scanner.advance(while: { $0 == "a" })
        #expect(run == "aaa")
        #expect(scanner.current == "b")
    }

    @Test
    func advanceWhileOnNonMatchReturnsEmpty() {
        var scanner = SourceScanner("b")
        let run = scanner.advance(while: { $0 == "a" })
        #expect(run == "")
        #expect(scanner.current == "b")
    }

    @Test
    func advanceToEndConsumesRemainingText() {
        var scanner = SourceScanner("abc")
        scanner.advanceToEnd()
        #expect(scanner.isAtEnd == true)
        #expect(scanner.location.utf8Offset == 3)
    }

    @Test
    func matchConsumesOnSuccess() {
        var scanner = SourceScanner("hello world")
        let matched = scanner.match("hello")
        #expect(matched == true)
        #expect(scanner.current == " ")
    }

    @Test
    func matchLeavesCursorUntouchedOnFailure() {
        var scanner = SourceScanner("hey")
        #expect(scanner.match("hello") == false)
        #expect(scanner.current == "h")
        #expect(scanner.location == .start)
    }

    @Test
    func matchFailsWhenSourceIsShorterThanPrefix() {
        var scanner = SourceScanner("he")
        #expect(scanner.match("hello") == false)
        #expect(scanner.location == .start)
    }

    @Test
    func matchIsCaseSensitiveByDefault() {
        var scanner = SourceScanner("BEGIN_SRC")
        #expect(scanner.match("begin_src") == false)
        #expect(scanner.location == .start)
    }

    @Test
    func matchCaseInsensitiveMatchesRegardlessOfCase() {
        var scanner = SourceScanner("BEGIN_SRC")
        let matched = scanner.match("begin_src", caseInsensitive: true)
        #expect(matched == true)
        #expect(scanner.isAtEnd == true)
    }

    @Test
    func matchCharacterConsumesOnSuccess() {
        var scanner = SourceScanner("#text")
        let matched = scanner.matchCharacter("#")
        #expect(matched == true)
        #expect(scanner.current == "t")
    }

    @Test
    func matchCharacterFailsWithoutConsuming() {
        var scanner = SourceScanner("text")
        #expect(scanner.matchCharacter("#") == false)
        #expect(scanner.current == "t")
    }

    @Test
    func spanFromStartCapturesConsumedRange() {
        var scanner = SourceScanner("hello")
        let start = scanner.location
        scanner.advanceToEnd()
        let span = scanner.span(from: start)
        #expect(span.start == .start)
        #expect(span.end.utf8Offset == 5)
    }

    @Test
    func textFromIndexReturnsConsumedSubstring() {
        var scanner = SourceScanner("hello")
        let startIndex = scanner.index
        scanner.advanceToEnd()
        #expect(scanner.text(from: startIndex) == "hello")
    }

    @Test
    func startingAtSeedsAbsoluteLocation() {
        let seed = SourceLocation(utf8Offset: 10, line: 3, column: 4)
        var scanner = SourceScanner(Substring("xy"), startingAt: seed)
        #expect(scanner.location == seed)
        scanner.advance()
        #expect(scanner.location.utf8Offset == 11)
        #expect(scanner.location.column == 5)
    }

    @Test
    func checkpointCopyRestoresPriorPosition() {
        var scanner = SourceScanner("abc")
        let checkpoint = scanner
        scanner.advanceToEnd()
        #expect(scanner.isAtEnd == true)
        scanner = checkpoint
        #expect(scanner.current == "a")
        #expect(scanner.location == .start)
    }
}
