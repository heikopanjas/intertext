import IntertextCore
import Testing

@testable import IntertextMarkdown

/// The flat YAML subset Intertext reads from front matter.
struct MarkdownFrontMatterTests {

    private func tree(_ source: String) -> MarkdownSyntaxTree {
        return MarkdownSyntaxTree(source: source, nodes: MarkdownBlockParser().parse(source))
    }

    private func frontMatter(_ source: String) -> MarkdownFrontMatter? {
        guard case .frontMatter(let frontMatter)? = self.tree(source).nodes.first else {
            return nil
        }
        return frontMatter
    }

    /// The value of the single entry in front matter whose body is `body`.
    private func value(_ body: String) -> String? {
        return self.frontMatter("---\n\(body)\n---\n")?.entries.first?.value
    }

    @Test
    func entriesSpansAndDelimiters() throws {
        let source = "---\nid: 3f2a\ntitle: \"Design Notes\"\n---\n# Heading\n"
        let tree = self.tree(source)
        let frontMatter = try #require(self.frontMatter(source))
        #expect(frontMatter.entries.map(\.key) == ["id", "title"])
        #expect(frontMatter.entries.map(\.value) == ["3f2a", "Design Notes"])
        let title = frontMatter.entries[1]
        #expect(tree.text(of: title.keySpan) == "title")
        #expect(tree.text(of: try #require(title.valueSpan)) == "\"Design Notes\"")
        #expect(tree.text(of: frontMatter.openingSpan) == "---")
        #expect(tree.text(of: frontMatter.closingSpan) == "---")
        #expect(tree.text(of: frontMatter.fullSpan) == "---\nid: 3f2a\ntitle: \"Design Notes\"\n---\n")
        #expect(tree.nodes.count == 2)
    }

    @Test(arguments: [
        ("plain: value", "value"),
        ("plain: two words  ", "two words"),
        ("plain: value # comment", "value"),
        ("plain: a#b", "a#b"),
        ("quoted: \"a \\\"b\\\" \\\\ c\"", "a \"b\" \\ c"),
        ("quoted: \"x\" # comment", "x"),
        ("single: 'it''s'", "it's"),
        ("single: 'x'   ", "x"),
        ("dashed-key.v2: yes", "yes")
    ])
    func flatScalars(body: String, expected: String) {
        #expect(self.value(body) == expected)
    }

    @Test(arguments: [
        "empty:",
        "flow: [a, b]",
        "map: {a: b}",
        "anchor: &a x",
        "alias: *a",
        "tag: !str x",
        "block: |",
        "folded: >",
        "comment: # only",
        "list: - x",
        "complex: ? x",
        "nested: a: b",
        "open: \"unterminated",
        "escape: \"\\n\"",
        "dangling: \"x\\",
        "junk: \"x\"y",
        "tight: \"x\"#c",
        "single: 'unterminated",
        "singleJunk: 'x'y"
    ])
    func valuesOutsideTheSubsetAreNil(body: String) {
        let entry = self.frontMatter("---\n\(body)\n---")?.entries.first
        #expect(entry != nil)
        #expect(entry?.value == nil)
    }

    @Test
    func indentedLinesContinueTheEntryAndMakeItNonScalar() throws {
        let source = "---\nauthors:\n  - Heiko\n  - Ann\ntitle: Notes\n---"
        let tree = self.tree(source)
        let frontMatter = try #require(self.frontMatter(source))
        #expect(frontMatter.entries.map(\.value) == [nil, "Notes"])
        #expect(tree.text(of: frontMatter.entries[0].span) == "authors:\n  - Heiko\n  - Ann")
        #expect(frontMatter.unrecognizedLineSpans.isEmpty == true)
    }

    @Test
    func continuedScalarBecomesNonScalar() {
        #expect(self.value("title: first\n  second") == nil)
    }

    @Test
    func commentsAndBlankLinesAreSkipped() {
        let frontMatter = self.frontMatter("---\n# a comment\n\n  # indented comment\nid: a\n---")
        #expect(frontMatter?.entries.map(\.key) == ["id"])
        #expect(frontMatter?.unrecognizedLineSpans.isEmpty == true)
    }

    @Test
    func topLevelNonEntryLinesAreUnrecognized() throws {
        let source = "---\n  orphan: indented\n- item\n:nokey\nkey:value\n---"
        let tree = self.tree(source)
        let frontMatter = try #require(self.frontMatter(source))
        #expect(frontMatter.entries.isEmpty == true)
        #expect(frontMatter.unrecognizedLineSpans.compactMap { tree.text(of: $0) } == ["  orphan: indented", "- item", ":nokey", "key:value"])
    }

    @Test
    func dotsCloseFrontMatterAndTrailingSpacesAreAllowed() {
        #expect(self.frontMatter("---  \nid: a\n...  \nText.")?.entries.count == 1)
    }

    @Test(arguments: ["---\nid: a\nno closing", "Text.\n---\nid: a\n---", " ---\nid: a\n---", "----\nid: a\n---"])
    func noFrontMatterUnlessClosedAndAtTheVeryStart(source: String) {
        #expect(self.frontMatter(source) == nil)
    }
}
