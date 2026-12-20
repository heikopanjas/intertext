import IntertextCore
import IntertextMarkdown
import IntertextOrg
import Testing

@testable import IntertextNormalize

/// Prose drops the spaces and tabs that start its lines: wrapped lines, indented
/// paragraphs, and paragraphs that continue a list item.
struct ProseIndentationTests {

    private static let cases: [(markdown: String, org: String, expected: [[Inline]])] = [
        ("- one\n\n  more", "- one\n\n  more", [[.text("one")], [.text("more")]]),
        ("- one\n  two", "- one\n  two", [[.text("one\ntwo")]]),
        ("  indented\n   wrapped", "  indented\n   wrapped", [[.text("indented\nwrapped")]]),
        ("a\n\t b", "a\n\t b", [[.text("a\nb")]]),
        ("a *b*\n  c", "a /b/\n  c", [[.text("a "), .emphasis([.text("b")]), .text("\nc")]]),
        ("- x\n\n  *a*", "- x\n\n  /a/", [[.text("x")], [.emphasis([.text("a")])]]),
        ("a  *b*  c", "a  /b/  c", [[.text("a  "), .emphasis([.text("b")]), .text("  c")]])
    ]

    @Test(arguments: Self.cases)
    func markdownProseDropsLineIndentation(markdown: String, org: String, expected: [[Inline]]) {
        let result = Normalizer().normalize(markdown: MarkdownParser().syntaxTree(markdown))
        #expect(Self.paragraphs(stripSpans(result.document).blocks) == expected)
        OriginVerifier(markdown).verify(result.document.blocks, result.origins)
    }

    @Test(arguments: Self.cases)
    func orgProseDropsLineIndentation(markdown: String, org: String, expected: [[Inline]]) {
        let result = Normalizer().normalize(org: OrgParser().syntaxTree(org))
        #expect(Self.paragraphs(stripSpans(result.document).blocks) == expected)
        OriginVerifier(org).verify(result.document.blocks, result.origins)
    }

    @Test
    func originsSkipTheDroppedIndentation() {
        let result = Normalizer().normalize(markdown: MarkdownParser().syntaxTree("- one\r\n  two"))
        let paragraph = result.origins.first?.children.first?.children.first
        #expect(
            paragraph?.inlines.first?.text == [
                TextOrigin(text: 0 ..< 3, source: 2 ..< 5),
                TextOrigin(text: 3 ..< 4, source: 5 ..< 7),
                TextOrigin(text: 4 ..< 7, source: 9 ..< 12)
            ])
    }

    /// The inlines of every paragraph in `blocks`, list items included, in order.
    private static func paragraphs(_ blocks: [Block]) -> [[Inline]] {
        var result: [[Inline]] = []
        for block in blocks {
            if case .paragraph(let paragraph) = block {
                result.append(paragraph.inlines)
            }
            if case .list(let list) = block {
                for item in list.items {
                    result += Self.paragraphs(item.blocks)
                }
            }
        }
        return result
    }
}
