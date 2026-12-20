import IntertextCore
import Testing

@testable import IntertextMarkdown

/// Verifies that every top-level `MarkdownInline` node's `span`, sliced
/// directly out of the source, tiles the region with no gaps, overlaps, or
/// drift. See `OrgInlineRoundTripTests` for why this is the only suite that
/// would catch a lost or duplicated character in the parser's flush
/// bookkeeping — the block-level `MarkdownRoundTripTests` cannot see inline
/// structure at all.
struct MarkdownInlineRoundTripTests {

    private static let fixtures: [String] = [
        "",
        "plain text",
        "*em*",
        "_em_",
        "**strong**",
        "__strong__",
        "`code`",
        "a *em* and **strong** and `code` end",
        "***x***",
        "****",
        "[a](b)",
        "[**a**](b)",
        "**[a](b)**",
        "[a [b](c) d](e)",
        "*a\nb*",
        "`see [a](b)`",
        "unterminated *em",
        "2*3*4",
        "snake_case_word",
        "__init__",
        "*ab* cd* ef",
        "`a``b`"
    ]

    @Test(arguments: Self.fixtures)
    func topLevelSpansTileTheSourceExactly(source: String) {
        let result = MarkdownInlineParser.parse(Substring(source), startingAt: .start)
        let reconstructed = result.map { Self.slice(source, $0.span) }.joined()
        #expect(reconstructed == source)
    }

    private static func slice(_ source: String, _ span: SourceSpan) -> String {
        let utf8 = source.utf8
        let start = utf8.index(utf8.startIndex, offsetBy: span.start.utf8Offset)
        let end = utf8.index(utf8.startIndex, offsetBy: span.end.utf8Offset)
        return String(decoding: utf8[start ..< end], as: UTF8.self)
    }
}
