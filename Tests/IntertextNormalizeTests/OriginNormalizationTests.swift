import IntertextCore
import IntertextMarkdown
import IntertextOrg
import Testing

@testable import IntertextNormalize

/// Origin maps from normalized text back to the source.
struct OriginNormalizationTests {

    private static let markdown = [
        "# Title *em* `code`\r\n\r\nSome **strong _nested_** text\r\nover [a *link*](b.md) lines. <!-- id: p1 -->\n",
        "- one\r\n- two\r\n  - deep `x`\n",
        "  ```swift\r\n  let a = 1\r\n    indented\r\n\r\n  ```\n",
        "```\n```\n",
        "[T](t.md) <!-- transclude -->\n\n<div>\r\nraw\r\n</div>\n",
        "a\rb\r\rc",
        ""
    ]

    private static let org = [
        "* TODO Title /em/ ~code~ :tag:\r\nBody *bold _under_ +strike+* =verb=\r\n[[https://x.org][a /link/]] end\n",
        "- one\r\n- two\r\n  1. deep\n",
        "  #+BEGIN_SRC swift\r\n  let a = 1\r\n    indented\r\n  #+END_SRC\n",
        "#+BEGIN_SRC\n#+END_SRC\n",
        "#+TRANSCLUDE: [[file:t.org][T /x/]]\n#+TRANSCLUDE: nothing\n:DRAWER:\n"
    ]

    @Test(arguments: Self.markdown)
    func markdownOriginsPointAtTheirSource(source: String) {
        let result = Normalizer().normalize(markdown: MarkdownParser().syntaxTree(source))
        OriginVerifier(source).verify(result.document.blocks, result.origins)
    }

    @Test(arguments: Self.org)
    func orgOriginsPointAtTheirSource(source: String) {
        let result = Normalizer().normalize(org: OrgParser().syntaxTree(source))
        OriginVerifier(source).verify(result.document.blocks, result.origins)
    }

    @Test
    func originsRecordNormalizedTerminatorsAndStrippedIndentation() {
        let source = "  ```\r\n  ab\r\n   c\n  ```\n"
        let result = Normalizer().normalize(markdown: MarkdownParser().syntaxTree(source))
        #expect(
            result.origins.first?.text == [
                TextOrigin(text: 0 ..< 2, source: 9 ..< 11),
                TextOrigin(text: 2 ..< 3, source: 11 ..< 13),
                TextOrigin(text: 3 ..< 6, source: 15 ..< 18)
            ])
    }

    @Test
    func handBuiltResultsHaveNoOrigins() {
        #expect(NormalizationResult(document: Document()).origins.isEmpty == true)
    }
}
