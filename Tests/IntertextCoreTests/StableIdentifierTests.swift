import Testing

@testable import IntertextCore

struct StableIdentifierTests {

    @Test(arguments: ["3f2a9c1e-7b4d-4e8a-9f0c-2d6b1a5e8c47", "20210101T120000", "a", "über-note", "x:y/z.v2", "a-b_c"])
    func validIDs(value: String) {
        #expect(StableIdentifier.isValid(value) == true)
    }

    @Test(arguments: ["", "has space", "tab\there", "new\nline", "a[b", "a]b", "a<b", "a-->b", "zero\u{200B}width", "bell\u{07}"])
    func invalidIDs(value: String) {
        #expect(StableIdentifier.isValid(value) == false)
    }

    @Test
    func validatesSubstrings() {
        let source = "id: abc"
        #expect(StableIdentifier.isValid(source.dropFirst(4)) == true)
    }

    @Test
    func documentAndHeadingIDsDefaultToNil() {
        #expect(Document().id == nil)
        #expect(Document(id: "a").id == "a")
        #expect(Heading(level: 1, title: []).id == nil)
        #expect(Heading(level: 1, title: [], id: "b").id == "b")
    }

    @Test
    func scannerTrimsTheRestOfTheLine() {
        var scanner = SourceScanner("key:  two words  ")
        _ = scanner.match("key:")
        let rest = scanner.scanTrimmedRest()
        #expect(rest.text == "two words")
        #expect(rest.span == SourceSpan(start: SourceLocation(utf8Offset: 6, line: 1, column: 7), end: SourceLocation(utf8Offset: 15, line: 1, column: 16)))
        #expect(scanner.isAtEnd == true)

        var blank = SourceScanner("key:   ")
        _ = blank.match("key:")
        let empty = blank.scanTrimmedRest()
        #expect(empty.text.isEmpty == true)
        #expect(empty.span == nil)
    }
}
