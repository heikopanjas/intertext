import IntertextCore
import Testing

@testable import IntertextOrg

/// Block-level round-trip fixtures for lists — flat, nested, loose, and
/// ordered with a non-1 start — mirroring `OrgRoundTripTests`. Since lists
/// are the first multi-line, recursive construct in this parser, span
/// tiling here is the check that would catch a bookkeeping bug the
/// block-parser unit tests (which mostly assert structure, not spans)
/// could miss.
struct OrgListRoundTripTests {

    private static let fixtures: [String] = [
        "- item",
        "- one\n- two",
        "1. one\n2. two",
        "5) five\n6) six",
        "- one\n  more text",
        "- one\n  - nested\n- two",
        "- one\n+ two",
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
        "  * nested item"
    ]

    @Test(arguments: Self.fixtures)
    func reconstructedSourceMatchesOriginal(source: String) {
        let tree = OrgBlockParser(configuration: .default).parseTree(source)
        #expect(tree.reconstructedSource == source)
    }

    @Test(arguments: Self.fixtures)
    func nodeSpansAreValidCharacterBoundaries(source: String) {
        let tree = OrgBlockParser(configuration: .default).parseTree(source)
        for node in tree.nodes {
            #expect(tree.text(of: node.fullSpan) != nil)
        }
    }
}

extension OrgBlockParser {
    fileprivate func parseTree(_ source: String) -> OrgSyntaxTree {
        return OrgSyntaxTree(source: source, nodes: self.parse(source))
    }
}
