import IntertextCore
import Testing

@testable import IntertextMarkdown

/// Block-level round-trip fixtures for lists — flat, nested, loose, ordered
/// with a non-1 start, and the Markdown-specific indentation cap — mirroring
/// `MarkdownRoundTripTests`. See `OrgListRoundTripTests` for why span tiling
/// is the check that would catch a bookkeeping bug the block-parser unit
/// tests (which mostly assert structure, not spans) could miss.
struct MarkdownListRoundTripTests {

    private static let fixtures: [String] = [
        "- item",
        "- one\n- two",
        "1. one\n2. two",
        "5) five\n6) six",
        "- one\n  more text",
        "- one\n  - nested\n- two",
        "- one\n+ two",
        "- one\n1. two",
        "- one\n\n- two",
        "- one\n\n  two",
        "- one\n\n\n- two",
        "- one\n\nparagraph",
        "- one\nplain text",
        "- one\n  - nested\ntext",
        "- one\n text",
        "- one\n    - over-indented",
        "- one\n  - nested\n+ two",
        "-   item",
        "   - item",
        "    - item",
        "- one\n  - two\n    - three"
    ]

    @Test(arguments: Self.fixtures)
    func reconstructedSourceMatchesOriginal(source: String) {
        let tree = MarkdownBlockParser().parseTree(source)
        #expect(tree.reconstructedSource == source)
    }

    @Test(arguments: Self.fixtures)
    func nodeSpansAreValidCharacterBoundaries(source: String) {
        let tree = MarkdownBlockParser().parseTree(source)
        for node in tree.nodes {
            #expect(tree.text(of: node.fullSpan) != nil)
        }
    }
}

extension MarkdownBlockParser {
    fileprivate func parseTree(_ source: String) -> MarkdownSyntaxTree {
        return MarkdownSyntaxTree(source: source, nodes: self.parse(source))
    }
}
