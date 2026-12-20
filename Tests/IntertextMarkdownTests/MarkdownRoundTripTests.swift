import IntertextCore
import Testing

@testable import IntertextMarkdown

struct MarkdownRoundTripTests {

    private static let fixtures: [String] = [
        "",
        "# Title",
        "# Title ##\n\nSome body text.\n",
        "paragraph one\nstill one\n\nparagraph two",
        "```swift\nlet x = 1\nlet y = 2\n```\n",
        "```swift\nunterminated body",
        "- a list item\n> a quote\n---\n<div>\n",
        "# One\n## Two\n### Three\n\nText under three.\n",
        "no trailing newline",
        "trailing newline\n",
        "\n\n\n",
        "  ```swift\n  indented body\n  ```",
        "# See [a](b \"c\")\n\nParagraph with [a link](dest) inline and [unterminated\n",
        "A *em* **strong** `code` paragraph.\n",
        "- one\n  - nested\n- two\n\n1. ordered\n2. items\n",
        "---\nid: 3f2a\ntitle: 'Notes'\nauthors:\n  - Heiko\n- stray\n---\n# Title <!-- id: 8c47 -->\n",
        "---\r\nid: a\r\n...\r\n## H ## <!--id:b-->  \r\nText",
        "---\nunclosed: front matter\n"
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

    @Test(arguments: ["\n", "\r\n", "\r"])
    func roundTripsAcrossLineEndingStyles(terminator: String) {
        let source = "# Heading" + terminator + "Body" + terminator + terminator + "```swift" + terminator + "x" + terminator + "```" + terminator
        let tree = MarkdownBlockParser().parseTree(source)
        #expect(tree.reconstructedSource == source)
    }
}

extension MarkdownBlockParser {
    fileprivate func parseTree(_ source: String) -> MarkdownSyntaxTree {
        return MarkdownSyntaxTree(source: source, nodes: self.parse(source))
    }
}
