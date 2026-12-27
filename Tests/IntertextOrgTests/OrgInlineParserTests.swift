import IntertextCore
import Testing

@testable import IntertextOrg

struct OrgInlineParserTests {

    private func parse(_ text: String) -> [OrgInline] {
        return OrgInlineParser.parse(Substring(text), startingAt: .start)
    }

    @Test
    func plainTextWithNoLinksYieldsOneTextNode() {
        let result = self.parse("hello world")
        #expect(result == [.text(OrgText(text: "hello world", span: SourceSpan(start: .start, end: SourceLocation(utf8Offset: 11, line: 1, column: 12))))])
    }

    @Test
    func emptyTextYieldsNoNodes() {
        #expect(self.parse("").isEmpty == true)
    }

    @Test
    func linkWithNoLabel() {
        let result = self.parse("[[target]]")
        #expect(result.count == 1)
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.target == "target")
        #expect(link.label.isEmpty == true)
        #expect(link.labelSpan == nil)
    }

    @Test
    func linkWithLabel() throws {
        let result = self.parse("[[target][label]]")
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.target == "target")
        let labelSpan = try #require(link.labelSpan)
        #expect(link.label == [.text(OrgText(text: "label", span: labelSpan))])
    }

    @Test
    func linkWithEmptyLabelHasNilLabelSpanAndEmptyLabel() {
        let result = self.parse("[[target][]]")
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.label.isEmpty == true)
        #expect(link.labelSpan == nil)
    }

    @Test
    func linkAtStartOfRegion() {
        let result = self.parse("[[t]] after")
        #expect(result.count == 2)
        guard case .link = result[0] else {
            Issue.record("expected .link")
            return
        }
        guard case .text(let text) = result[1] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == " after")
    }

    @Test
    func linkAtEndOfRegion() {
        let result = self.parse("before [[t]]")
        #expect(result.count == 2)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "before ")
        guard case .link = result[1] else {
            Issue.record("expected .link")
            return
        }
    }

    @Test
    func linkFillingTheWholeRegionYieldsNoSurroundingText() {
        let result = self.parse("[[t]]")
        #expect(result.count == 1)
        guard case .link = result[0] else {
            Issue.record("expected .link")
            return
        }
    }

    @Test
    func severalLinksInOneRegion() {
        let result = self.parse("[[a]] and [[b]]")
        #expect(result.count == 3)
        guard case .link(let first) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(first.target == "a")
        guard case .text(let middle) = result[1] else {
            Issue.record("expected .text")
            return
        }
        #expect(middle.text == " and ")
        guard case .link(let second) = result[2] else {
            Issue.record("expected .link")
            return
        }
        #expect(second.target == "b")
    }

    @Test
    func linkCanSpanAnEmbeddedLineBreak() throws {
        let result = self.parse("see [[file:a.org][multi\nline]] label")
        guard case .link(let link) = result[1] else {
            Issue.record("expected .link")
            return
        }
        let labelSpan = try #require(link.labelSpan)
        #expect(link.label == [.text(OrgText(text: "multi\nline", span: labelSpan))])
    }

    @Test
    func unterminatedOpenBracketFallsBackToLiteralText() {
        let result = self.parse("not [[a link")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "not [[a link")
    }

    @Test
    func targetWithoutClosingBracketIsLiteralText() {
        let result = self.parse("[[unterminated")
        #expect(result == [.text(OrgText(text: "[[unterminated", span: SourceSpan(start: .start, end: SourceLocation(utf8Offset: 14, line: 1, column: 15))))])
    }

    @Test
    func labelWithoutClosingBracketIsLiteralText() {
        let result = self.parse("[[t][unterminated")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "[[t][unterminated")
    }

    @Test
    func labelMissingFinalClosingBracketIsLiteralText() {
        // Target closes, label closes once, but the second required `]` is missing.
        let result = self.parse("[[t][label]x")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "[[t][label]x")
    }

    @Test
    func targetClosedButNeitherLabelNorDoubleCloseFollows() {
        // `[[t]` followed by something that is neither `]` nor `[`.
        let result = self.parse("[[t]x")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "[[t]x")
    }

    @Test
    func singleOpenBracketIsLiteralText() {
        let result = self.parse("a [ b")
        #expect(result == [.text(OrgText(text: "a [ b", span: SourceSpan(start: .start, end: SourceLocation(utf8Offset: 5, line: 1, column: 6))))])
    }

    @Test
    func retryAfterFailedLinkCanStillFindARealLinkLater() {
        let result = self.parse("[[unterminated then [[real]]")
        #expect(result.count == 2)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "[[unterminated then ")
        guard case .link(let link) = result[1] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.target == "real")
    }

    @Test
    func startingAtSeedsAbsoluteSpans() {
        let seed = SourceLocation(utf8Offset: 100, line: 5, column: 3)
        let result = OrgInlineParser.parse(Substring("[[t]]"), startingAt: seed)
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.span.start == seed)
    }

    // MARK: - Emphasis, strong, underline, and strikethrough spans

    @Test(arguments: [
        ("*bold*", OrgEmphasisMarker.asterisk),
        ("/italic/", OrgEmphasisMarker.slash),
        ("_underline_", OrgEmphasisMarker.underscore),
        ("+strikethrough+", OrgEmphasisMarker.plus)
    ])
    func eachEmphasisMarkerAtStartOfRegion(source: String, marker: OrgEmphasisMarker) throws {
        let result = self.parse(source)
        #expect(result.count == 1)
        guard case .emphasis(let emphasis) = result[0] else {
            Issue.record("expected .emphasis")
            return
        }
        #expect(emphasis.marker == marker)
        let inner = try #require(emphasis.children.first)
        guard case .text(let text) = inner else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == String(source.dropFirst().dropLast()))
    }

    @Test
    func emphasisAfterWhitespaceIsValidOpener() {
        let result = self.parse("a *bold* end")
        #expect(result.count == 3)
        guard case .emphasis = result[1] else {
            Issue.record("expected .emphasis")
            return
        }
    }

    @Test
    func emphasisAfterInvalidPreCharIsLiteralText() {
        // "a" is not a valid pre-context, so neither "*" ever opens — this
        // is the guard that keeps ordinary prose like "2*3*4" from mangling.
        let result = self.parse("a*bold* end")
        #expect(result == [.text(OrgText(text: "a*bold* end", span: SourceSpan(start: .start, end: SourceLocation(utf8Offset: 11, line: 1, column: 12))))])
    }

    @Test
    func openerFollowedByWhitespaceIsLiteralText() {
        let result = self.parse("* bold*")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "* bold*")
    }

    @Test
    func openerImmediatelyFollowedBySameMarkerIsLiteralText() {
        let result = self.parse("__init__")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "__init__")
    }

    @Test
    func noClosingMarkerIsLiteralText() {
        let result = self.parse("a *bold")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "a *bold")
    }

    @Test
    func closerPrecededByWhitespaceIsLiteralText() {
        let result = self.parse("*bold * more")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "*bold * more")
    }

    @Test
    func closerFollowedByInvalidPostCharIsLiteralText() {
        // The prose-safety case: without the post-char rule, every Unix
        // path would parse "usr" as emphasis.
        let result = self.parse("/usr/local/bin")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "/usr/local/bin")
    }

    @Test
    func closerFollowedByPunctuationIsAValidCloser() {
        let result = self.parse("a /it/, more")
        #expect(result.count == 3)
        guard case .emphasis(let emphasis) = result[1] else {
            Issue.record("expected .emphasis")
            return
        }
        #expect(emphasis.marker == .slash)
        guard case .text(let text) = result[2] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == ", more")
    }

    @Test
    func closerAtEndOfRegionIsAValidCloser() {
        let result = self.parse("a /it/")
        #expect(result.count == 2)
        guard case .emphasis(let emphasis) = result[1] else {
            Issue.record("expected .emphasis")
            return
        }
        #expect(emphasis.marker == .slash)
    }

    @Test
    func differentMarkersNestInsideEmphasis() throws {
        let result = self.parse("*bold /it/ done*")
        #expect(result.count == 1)
        guard case .emphasis(let outer) = result[0] else {
            Issue.record("expected .emphasis")
            return
        }
        #expect(outer.marker == .asterisk)
        #expect(outer.children.count == 3)
        guard case .emphasis(let inner) = outer.children[1] else {
            Issue.record("expected nested .emphasis")
            return
        }
        #expect(inner.marker == .slash)
        let innerText = try #require(inner.children.first)
        guard case .text(let text) = innerText else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "it")
    }

    /// The spans of all emphasis and literals in a source, outermost first, as Emacs's org-element finds them.
    @Test(arguments: [
        ("/*b*/", ["/*b*/", "*b*"]), ("*/b/*", ["*/b/*", "/b/"]), ("a /*b* c/ d", ["/*b* c/", "*b*"]), ("a /b *c*/ d", ["/b *c*/", "*c*"]),
        ("_/*x*/_", ["_/*x*/_", "/*x*/", "*x*"]), ("+*x*+.", ["+*x*+", "*x*"]), ("/~x~/", ["/~x~/", "~x~"]), ("~/x/~", ["~/x/~"]),
        ("/a/*b*", []), ("*a*/b/", []), ("a/*b*/", []), ("/*b*/c", [])
    ])
    func markersMayTouchTheOnesAroundThem(source: String, expected: [String]) {
        func spans(_ inlines: [OrgInline]) -> [String] {
            return inlines.flatMap { inline -> [String] in
                switch inline {
                    case .emphasis(let emphasis):
                        return [Self.text(emphasis.span, of: source)] + spans(emphasis.children)
                    case .literal(let literal):
                        return [Self.text(literal.span, of: source)]
                    case .text, .link:
                        return []
                }
            }
        }
        #expect(spans(self.parse(source)) == expected)
    }

    private static func text(_ span: SourceSpan, of source: String) -> String {
        return String(decoding: Array(source.utf8)[span.start.utf8Offset ..< span.end.utf8Offset], as: UTF8.self)
    }

    @Test
    func firstMatchingCloserEndsTheSpanEvenWithMoreOfTheSameMarkerLater() {
        // The closer test runs before dispatch, so the first "*ab*" closes
        // the span outright rather than the third "*" reopening a nested
        // one — this is what makes prose with more than two of the same
        // marker degrade predictably instead of mis-nesting.
        let result = self.parse("*ab* cd* ef")
        #expect(result.count == 2)
        guard case .emphasis(let emphasis) = result[0] else {
            Issue.record("expected .emphasis")
            return
        }
        #expect(emphasis.marker == .asterisk)
        guard case .text(let text) = result[1] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == " cd* ef")
    }

    @Test
    func multiLineEmphasisContentIsAllowed() {
        let result = self.parse("*a\nb*")
        #expect(result.count == 1)
        guard case .emphasis(let emphasis) = result[0] else {
            Issue.record("expected .emphasis")
            return
        }
        #expect(emphasis.contentSpan.end.line == 2)
    }

    @Test
    func snakeCaseIsNotMangledByUnderscoreEmphasis() {
        let result = self.parse("snake_case_word")
        #expect(result == [.text(OrgText(text: "snake_case_word", span: SourceSpan(start: .start, end: SourceLocation(utf8Offset: 15, line: 1, column: 16))))])
    }

    // MARK: - Literal (code/verbatim) spans

    @Test(arguments: [
        ("~code~", OrgLiteralMarker.tilde),
        ("=verbatim=", OrgLiteralMarker.equals)
    ])
    func eachLiteralMarkerAtStartOfRegion(source: String, marker: OrgLiteralMarker) {
        let result = self.parse(source)
        #expect(result.count == 1)
        guard case .literal(let literal) = result[0] else {
            Issue.record("expected .literal")
            return
        }
        #expect(literal.marker == marker)
        #expect(literal.text == String(source.dropFirst().dropLast()))
    }

    @Test
    func literalContentIsNeverReparsedAsInlineNodes() {
        let result = self.parse("~[[a][b]]~")
        #expect(result.count == 1)
        guard case .literal(let literal) = result[0] else {
            Issue.record("expected .literal")
            return
        }
        #expect(literal.text == "[[a][b]]")
    }

    @Test
    func literalContentIgnoresEmphasisMarkers() {
        let result = self.parse("~*b*~")
        #expect(result.count == 1)
        guard case .literal(let literal) = result[0] else {
            Issue.record("expected .literal")
            return
        }
        #expect(literal.text == "*b*")
    }

    @Test
    func literalOpenerFollowedByWhitespaceIsLiteralText() {
        let result = self.parse("~ code~")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "~ code~")
    }

    @Test
    func literalClosedButPrecededByWhitespaceIsLiteralText() {
        let result = self.parse("~code ~ end")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "~code ~ end")
    }

    @Test
    func literalClosedButFollowedByInvalidPostCharIsLiteralText() {
        let result = self.parse("~code~end")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "~code~end")
    }

    @Test
    func literalNoClosingMarkerIsLiteralText() {
        let result = self.parse("a ~code")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "a ~code")
    }

    // MARK: - Prose that must not be mangled

    @Test
    func httpUrlWithSlashesIsNotMangledByItalicMarker() {
        let result = self.parse("http://a.com/b/c")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "http://a.com/b/c")
    }
}
