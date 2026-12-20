import IntertextCore
import Testing

@testable import IntertextMarkdown

struct MarkdownInlineParserTests {

    private func parse(_ text: String) -> [MarkdownInline] {
        return MarkdownInlineParser.parse(Substring(text), startingAt: .start)
    }

    @Test
    func plainTextWithNoLinksYieldsOneTextNode() {
        let result = self.parse("hello world")
        #expect(result == [.text(MarkdownText(text: "hello world", span: SourceSpan(start: .start, end: SourceLocation(utf8Offset: 11, line: 1, column: 12))))])
    }

    @Test
    func emptyTextYieldsNoNodes() {
        #expect(self.parse("").isEmpty == true)
    }

    @Test
    func simpleLink() {
        let result = self.parse("[label](dest)")
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.label == [.text(MarkdownText(text: "label", span: link.labelSpan))])
        #expect(link.destination == "dest")
        #expect(link.title == nil)
    }

    @Test
    func linkWithTitleInDoubleQuotes() {
        let result = self.parse("[a](b \"c\")")
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.destination == "b")
        #expect(link.title == "c")
    }

    @Test
    func linkWithTitleInSingleQuotes() {
        let result = self.parse("[a](b 'c')")
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.title == "c")
    }

    @Test
    func linkWithTitleInParens() {
        let result = self.parse("[a](b (c))")
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.title == "c")
    }

    @Test
    func linkWithAngleBracketDestination() {
        let result = self.parse("[a](<b c>)")
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.destination == "b c")
    }

    @Test
    func linkWithEmptyAngleBracketDestination() {
        let result = self.parse("[a](<>)")
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.destination == "")
    }

    @Test
    func linkDestinationWithBalancedParens() {
        let result = self.parse("[a](b(c)d)")
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.destination == "b(c)d")
    }

    @Test
    func emptyLabelHasEmptyLabelArray() {
        let result = self.parse("[](dest)")
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.label.isEmpty == true)
    }

    @Test
    func imageMarkerIsNotParsedAsALink() {
        let result = self.parse("![alt](src)")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "![alt](src)")
    }

    @Test
    func linkAtStartOfRegion() {
        let result = self.parse("[a](b) after")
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
        let result = self.parse("before [a](b)")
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
    func severalLinksInOneRegion() {
        let result = self.parse("[a](x) and [b](y)")
        #expect(result.count == 3)
        guard case .link(let first) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(first.destination == "x")
        guard case .text(let middle) = result[1] else {
            Issue.record("expected .text")
            return
        }
        #expect(middle.text == " and ")
        guard case .link(let second) = result[2] else {
            Issue.record("expected .link")
            return
        }
        #expect(second.destination == "y")
    }

    @Test
    func labelWithNestedBalancedBrackets() {
        let result = self.parse("[a [nested] b](dest)")
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.label == [.text(MarkdownText(text: "a [nested] b", span: link.labelSpan))])
    }

    @Test
    func escapedBracketInLabelDoesNotCloseIt() {
        let result = self.parse("[a\\]b](dest)")
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.label == [.text(MarkdownText(text: "a\\]b", span: link.labelSpan))])
    }

    @Test
    func escapedDelimiterInTitleDoesNotCloseIt() {
        let result = self.parse("[a](b \"has \\\" quote\")")
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.title == "has \\\" quote")
    }

    @Test
    func labelCanSpanAnEmbeddedLineBreak() {
        let result = self.parse("see [multi\nline](dest) label")
        guard case .link(let link) = result[1] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.label == [.text(MarkdownText(text: "multi\nline", span: link.labelSpan))])
    }

    // MARK: - Malformed links fall back to literal text

    @Test
    func unterminatedLabelIsLiteralText() {
        let result = self.parse("[unterminated")
        #expect(result == [.text(MarkdownText(text: "[unterminated", span: SourceSpan(start: .start, end: SourceLocation(utf8Offset: 13, line: 1, column: 14))))])
    }

    @Test
    func labelWithoutFollowingParenIsLiteralText() {
        let result = self.parse("[a]no paren")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "[a]no paren")
    }

    @Test
    func whitespaceBetweenLabelAndParenIsLiteralText() {
        let result = self.parse("[a] (dest)")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "[a] (dest)")
    }

    @Test
    func unterminatedAngleBracketDestinationIsLiteralText() {
        let result = self.parse("[a](<dest")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "[a](<dest")
    }

    @Test
    func unterminatedTitleIsLiteralText() {
        let result = self.parse("[a](b \"unterminated)")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "[a](b \"unterminated)")
    }

    @Test
    func missingClosingParenIsLiteralText() {
        let result = self.parse("[a](b")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "[a](b")
    }

    @Test
    func retryAfterFailedLinkCanStillFindARealLinkLater() {
        let result = self.parse("[a] no paren then [b](y)")
        #expect(result.count == 2)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "[a] no paren then ")
        guard case .link(let link) = result[1] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.destination == "y")
    }

    @Test
    func startingAtSeedsAbsoluteSpans() {
        let seed = SourceLocation(utf8Offset: 100, line: 5, column: 3)
        let result = MarkdownInlineParser.parse(Substring("[a](b)"), startingAt: seed)
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.span.start == seed)
    }

    // MARK: - Emphasis and strong emphasis

    @Test(arguments: [
        ("*em*", MarkdownEmphasisMarker.asterisk),
        ("_em_", MarkdownEmphasisMarker.underscore),
        ("**strong**", MarkdownEmphasisMarker.doubleAsterisk),
        ("__strong__", MarkdownEmphasisMarker.doubleUnderscore)
    ])
    func eachEmphasisMarkerAtStartOfRegion(source: String, marker: MarkdownEmphasisMarker) throws {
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
        let delimiterLength = marker.length
        #expect(text.text == String(source.dropFirst(delimiterLength).dropLast(delimiterLength)))
    }

    @Test
    func runOfThreeAsterisksNestsStrongContainingEmphasis() throws {
        let result = self.parse("***x***")
        #expect(result.count == 1)
        guard case .emphasis(let outer) = result[0] else {
            Issue.record("expected .emphasis")
            return
        }
        #expect(outer.marker == .doubleAsterisk)
        let innerNode = try #require(outer.children.first)
        guard case .emphasis(let inner) = innerNode else {
            Issue.record("expected nested .emphasis")
            return
        }
        #expect(inner.marker == .asterisk)
        let innerText = try #require(inner.children.first)
        guard case .text(let text) = innerText else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "x")
    }

    @Test
    func runOfFourAsterisksCapsAtTwoAndFailsOnEmptyContent() {
        // "****": strong opens taking 2, but the immediate closer test on the
        // remaining "**" sees the same length-2 entry already open, so
        // content is empty and the whole thing degrades to literal text
        // rather than silently dropping 4 characters as `.strong([])`.
        let result = self.parse("****")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "****")
    }

    @Test
    func openerFollowedByWhitespaceIsLiteralText() {
        let result = self.parse("a * b * c")
        #expect(result == [.text(MarkdownText(text: "a * b * c", span: SourceSpan(start: .start, end: SourceLocation(utf8Offset: 9, line: 1, column: 10))))])
    }

    @Test
    func openerAtEndOfRegionIsLiteralText() {
        let result = self.parse("a *")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "a *")
    }

    @Test
    func closerPrecededByWhitespaceIsLiteralText() {
        let result = self.parse("*a * b")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "*a * b")
    }

    @Test
    func noClosingDelimiterIsLiteralText() {
        let result = self.parse("a *b")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "a *b")
    }

    @Test
    func emptyStrongContentIsLiteralText() {
        let result = self.parse("**")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "**")
    }

    @Test
    func underscoreIntrawordIsLiteralText() {
        let result = self.parse("a_b_c")
        #expect(result == [.text(MarkdownText(text: "a_b_c", span: SourceSpan(start: .start, end: SourceLocation(utf8Offset: 5, line: 1, column: 6))))])
    }

    @Test
    func underscoreAfterWhitespaceIsAValidOpener() {
        let result = self.parse("a _b_ c")
        #expect(result.count == 3)
        guard case .emphasis(let emphasis) = result[1] else {
            Issue.record("expected .emphasis")
            return
        }
        #expect(emphasis.marker == .underscore)
    }

    @Test
    func underscoreCloserFollowedByAlphanumericIsLiteralText() {
        // The closing-side mirror of the opener's intraword rule: "_b_c"
        // never closes because "c" sits directly against the closer.
        let result = self.parse("_b_c")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "_b_c")
    }

    @Test
    func snakeCaseWordIsNotMangledByUnderscoreEmphasis() {
        let result = self.parse("snake_case_word")
        #expect(result == [.text(MarkdownText(text: "snake_case_word", span: SourceSpan(start: .start, end: SourceLocation(utf8Offset: 15, line: 1, column: 16))))])
    }

    @Test
    func doubleUnderscoreDunderIdentifierBecomesStrongPerCommonMark() {
        // A double-underscore run with nothing (or whitespace) on its outer
        // side is both a valid opener and closer under CommonMark's
        // underscore flanking rules — this is a well-known real-world
        // Markdown quirk (Python dunder methods getting bolded), and our
        // simplified matching agrees with it rather than special-casing
        // identifiers. Contrast with org, which has its own distinct
        // "not immediately followed by the same marker" rule that avoids this.
        let result = self.parse("__init__")
        #expect(result.count == 1)
        guard case .emphasis(let emphasis) = result[0] else {
            Issue.record("expected .emphasis")
            return
        }
        #expect(emphasis.marker == .doubleUnderscore)
    }

    @Test
    func sameKindAlreadyOpenClosesRatherThanReopening() {
        // The closer test runs before dispatch, so the first "*ab*" closes
        // outright — a naive re-open would instead nest, or fail entirely.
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
    func linkRecursesIntoEmphasisLabel() throws {
        let result = self.parse("[**a**](b)")
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        let inner = try #require(link.label.first)
        guard case .emphasis(let emphasis) = inner else {
            Issue.record("expected .emphasis")
            return
        }
        #expect(emphasis.marker == .doubleAsterisk)
    }

    @Test
    func emphasisRecursesIntoLinkChild() throws {
        let result = self.parse("**[a](b)**")
        guard case .emphasis(let emphasis) = result[0] else {
            Issue.record("expected .emphasis")
            return
        }
        let inner = try #require(emphasis.children.first)
        guard case .link(let link) = inner else {
            Issue.record("expected .link")
            return
        }
        #expect(link.destination == "b")
    }

    @Test
    func linkInsideLabelIsRejectedAndLabelStaysLiteral() {
        let result = self.parse("[a [b](c) d](e)")
        guard case .link(let link) = result[0] else {
            Issue.record("expected .link")
            return
        }
        #expect(link.destination == "e")
        #expect(link.label == [.text(MarkdownText(text: "a [b](c) d", span: link.labelSpan))])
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

    // MARK: - Inline code spans

    @Test
    func simpleCodeSpan() {
        let result = self.parse("`code`")
        #expect(result.count == 1)
        guard case .codeSpan(let codeSpan) = result[0] else {
            Issue.record("expected .codeSpan")
            return
        }
        #expect(codeSpan.text == "code")
    }

    @Test
    func doubleBacktickFenceAllowsEmbeddedSingleBacktick() {
        let result = self.parse("``a`b``")
        #expect(result.count == 1)
        guard case .codeSpan(let codeSpan) = result[0] else {
            Issue.record("expected .codeSpan")
            return
        }
        #expect(codeSpan.text == "a`b")
    }

    @Test
    func closerMustMatchFenceLengthExactly() {
        let result = self.parse("`a``b`")
        #expect(result.count == 1)
        guard case .codeSpan(let codeSpan) = result[0] else {
            Issue.record("expected .codeSpan")
            return
        }
        #expect(codeSpan.text == "a``b")
    }

    @Test
    func unterminatedCodeSpanIsLiteralText() {
        let result = self.parse("a `b")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "a `b")
    }

    @Test
    func emptyCodeSpanIsLiteralText() {
        let result = self.parse("``")
        #expect(result.count == 1)
        guard case .text(let text) = result[0] else {
            Issue.record("expected .text")
            return
        }
        #expect(text.text == "``")
    }

    @Test
    func codeSpanTakesPrecedenceOverLinkBrackets() {
        // Retires the doc-comment limitation this parser used to have: a
        // bracket pair inside a code span must not be parsed as a link.
        let result = self.parse("`see [a](b)`")
        #expect(result.count == 1)
        guard case .codeSpan(let codeSpan) = result[0] else {
            Issue.record("expected .codeSpan")
            return
        }
        #expect(codeSpan.text == "see [a](b)")
    }

    // MARK: - Prose that must not be mangled

    @Test
    func arithmeticExpressionsAreMangledByAsteriskEmphasisPerCommonMark() {
        // Simplified matching agrees with CommonMark here (unlike org, which
        // has an explicit pre/post-character rule that protects this case) —
        // documented as accepted behavior, not tested as a bug.
        let result = self.parse("2*3*4")
        #expect(result.count == 3)
        guard case .emphasis(let emphasis) = result[1] else {
            Issue.record("expected .emphasis")
            return
        }
        #expect(emphasis.marker == .asterisk)
    }
}
