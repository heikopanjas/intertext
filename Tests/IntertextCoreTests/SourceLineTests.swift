import Testing

@testable import IntertextCore

struct SourceLineTests {

    @Test
    func emptySourceProducesNoLines() {
        #expect(SourceLine.split("").isEmpty == true)
    }

    @Test
    func singleLineWithoutTrailingTerminator() {
        let lines = SourceLine.split("abc")
        #expect(lines.count == 1)
        #expect(lines[0].text == "abc")
        #expect(lines[0].terminator == "")
        #expect(lines[0].span == lines[0].fullSpan)
    }

    @Test(arguments: ["\n", "\r\n", "\r"])
    func singleLineWithTrailingTerminator(terminator: String) {
        let source = "abc" + terminator
        let lines = SourceLine.split(source)
        #expect(lines.count == 1)
        #expect(lines[0].text == "abc")
        #expect(lines[0].terminator == Substring(terminator))
        #expect(lines[0].fullSpan.end.utf8Offset == source.utf8.count)
    }

    @Test(arguments: ["\n", "\r\n", "\r"])
    func twoLinesSeparatedByTerminatorAdvanceLineAndColumn(terminator: String) {
        let lines = SourceLine.split("abc" + terminator + "def")
        #expect(lines.count == 2)
        #expect(lines[0].text == "abc")
        #expect(lines[1].text == "def")
        #expect(lines[1].span.start.line == 2)
        #expect(lines[1].span.start.column == 1)
    }

    @Test(arguments: ["\n", "\r\n", "\r"])
    func terminatorOnlySourceProducesOneBlankLine(terminator: String) {
        let lines = SourceLine.split(terminator)
        #expect(lines.count == 1)
        #expect(lines[0].text == "")
        #expect(lines[0].isBlank == true)
    }

    @Test(arguments: ["\n", "\r\n", "\r"])
    func consecutiveTerminatorsProduceABlankLine(terminator: String) {
        let lines = SourceLine.split("a" + terminator + terminator + "b")
        #expect(lines.count == 3)
        #expect(lines[1].text == "")
        #expect(lines[1].isBlank == true)
        #expect(lines[2].text == "b")
    }

    @Test
    func loneCRAtEndOfFileIsATerminator() {
        let lines = SourceLine.split("a\r")
        #expect(lines.count == 1)
        #expect(lines[0].text == "a")
        #expect(lines[0].terminator == "\r")
    }

    @Test
    func leadingSpaceCountCountsOnlyLeadingSpaces() {
        let lines = SourceLine.split("   \tabc  ")
        #expect(lines[0].leadingSpaceCount == 3)
    }

    @Test
    func isBlankTrueForWhitespaceOnlyLine() {
        let lines = SourceLine.split("   \t  ")
        #expect(lines[0].isBlank == true)
    }

    @Test
    func isBlankFalseWhenLineHasContent() {
        let lines = SourceLine.split("  a  ")
        #expect(lines[0].isBlank == false)
    }

    @Test
    func nonASCIILineTracksUTF8OffsetsAcrossLines() {
        let lines = SourceLine.split("é\nb")
        #expect(lines[0].span.end.utf8Offset == 2)
        #expect(lines[1].span.start.utf8Offset == 3)
    }

    @Test
    func splitTiling() {
        let source = "one\r\ntwo\nthree"
        let lines = SourceLine.split(source)
        var offset = 0
        for line in lines {
            #expect(line.fullSpan.start.utf8Offset == offset)
            offset = line.fullSpan.end.utf8Offset
        }
        #expect(offset == source.utf8.count)
    }
}
