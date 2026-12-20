import IntertextCore
import Testing

@testable import IntertextOrg

/// Verifies that every top-level `OrgInline` node's `span`, sliced directly
/// out of the source, tiles the region with no gaps, overlaps, or drift.
///
/// `OrgRoundTripTests` concatenates block `fullSpan`s and so cannot see
/// inline structure at all — before this change that was fine, since every
/// inline was `.text`, but emphasis/literal spans make span bookkeeping a
/// real place for a bug to hide. This is the only suite that would catch a
/// lost or duplicated character in `OrgInlineParser`'s flush bookkeeping.
struct OrgInlineRoundTripTests {

    private static let fixtures: [String] = [
        "",
        "plain text",
        "*bold*",
        "/italic/",
        "_underline_",
        "+strikethrough+",
        "~code~",
        "=verbatim=",
        "a *bold* and /italic/ and ~code~ and _underline_ and +strike+ end",
        "*bold /it/ done*",
        "[[target]]",
        "[[target][*bold* label]]",
        "*a\nb*",
        "~[[a][b]]~",
        "unterminated *bold",
        "/usr/local/bin",
        "snake_case_word",
        "__init__",
        "*ab* cd* ef"
    ]

    @Test(arguments: Self.fixtures)
    func topLevelSpansTileTheSourceExactly(source: String) {
        let result = OrgInlineParser.parse(Substring(source), startingAt: .start)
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
