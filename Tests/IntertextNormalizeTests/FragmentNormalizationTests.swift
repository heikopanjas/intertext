import IntertextCore
import IntertextMarkdown
import IntertextOrg
import Testing

@testable import IntertextNormalize

/// Fragment IDs and transclusion blocks, from real org and Markdown input.
struct FragmentNormalizationTests {

    private func org(_ source: String) -> NormalizationResult {
        return Normalizer().normalize(org: OrgParser().syntaxTree(source))
    }

    private func markdown(_ source: String) -> NormalizationResult {
        return Normalizer().normalize(markdown: MarkdownParser().syntaxTree(source))
    }

    /// Each block's fragment ID, `nil` for blocks that can't carry one.
    private func ids(_ blocks: [Block]) -> [String?] {
        return blocks.map { block in
            switch block {
                case .paragraph(let paragraph):
                    return paragraph.id
                case .list(let list):
                    return list.id
                case .codeBlock(let codeBlock):
                    return codeBlock.id
                default:
                    return nil
            }
        }
    }

    private func transclusion(_ result: NormalizationResult) -> TransclusionBlock? {
        guard case .transclusion(let transclusion)? = result.document.blocks.first else {
            return nil
        }
        return transclusion
    }

    // MARK: - org fragment IDs

    @Test
    func orgAttrIntertextIDsAnnotateTheBlockBelow() {
        let source =
            "#+ATTR_INTERTEXT: :id p1\nText.\n\n#+NAME: rules\n#+ATTR_INTERTEXT: :class x :id l1\n- a\n\n#+ATTR_INTERTEXT: :id c1\n#+BEGIN_SRC swift\nx\n#+END_SRC\n\n#+ATTR_INTERTEXT: :class only\nPlain.\n"
        let result = self.org(source)
        #expect(self.ids(result.document.blocks) == ["p1", "l1", "c1", nil])
        #expect(result.diagnostics.isEmpty == true)
    }

    @Test(arguments: [
        ("#+ATTR_INTERTEXT: :id\nText.", "isn't a plain value"),
        ("#+ATTR_INTERTEXT: :id :class\nText.", "isn't a plain value"),
        ("#+ATTR_INTERTEXT: :id a]b\nText.", "invalid ID"),
        ("#+ATTR_INTERTEXT: :id a\n#+ATTR_INTERTEXT: :id b\nText.", "repeated #+ATTR_INTERTEXT :id")
    ])
    func orgUnusableFragmentIDs(source: String, message: String) {
        let result = self.org(source)
        #expect(self.ids(result.document.blocks) == [nil])
        #expect(result.diagnostics.first?.message.contains(message) == true)
    }

    // MARK: - Markdown fragment IDs

    @Test
    func markdownParagraphIDsAndTrimmedText() {
        let result = self.markdown("Typography rules.   <!-- id: p1 -->\n\nAlone <!-- id: p2 -->\n\n<!-- id: p3 --> stays raw HTML\n")
        #expect(self.ids(result.document.blocks) == ["p1", "p2", nil])
        guard case .paragraph(let paragraph) = result.document.blocks[0] else {
            Issue.record("expected a paragraph")
            return
        }
        #expect(paragraph.inlines == [.text("Typography rules.")])
    }

    @Test
    func twoInlineCommentsRepeat() {
        let result = self.markdown("Text <!-- id: a --> <!-- id: b -->\n")
        #expect(self.ids(result.document.blocks) == [nil])
        #expect(result.diagnostics.map(\.severity) == [.error])
        guard case .paragraph(let paragraph) = result.document.blocks[0] else {
            Issue.record("expected a paragraph")
            return
        }
        #expect(paragraph.inlines == [.text("Text")])
    }

    @Test
    func markdownListItemIDsComeFromTheItemsOwnText() throws {
        let result = self.markdown("- first <!-- id: i1 -->\n  - nested <!-- id: i2 -->\n- second\n")
        guard case .list(let list) = try #require(result.document.blocks.first) else {
            Issue.record("expected a list")
            return
        }
        #expect(list.items.map(\.id) == ["i1", nil])
        guard case .paragraph(let paragraph) = list.items[0].blocks[0], case .list(let nested) = list.items[0].blocks[1] else {
            Issue.record("expected a paragraph and a nested list")
            return
        }
        #expect(paragraph.id == nil)
        #expect(nested.items.map(\.id) == ["i2"])
    }

    @Test
    func markdownIDLinesAnnotateTheBlockBelow() {
        let result = self.markdown("<!-- id: c1 -->\n```swift\nx\n```\n<!-- id: l1 -->\n- a\n\n<!-- id: p1 -->\nText.\n")
        #expect(self.ids(result.document.blocks) == ["c1", "l1", "p1"])
        #expect(result.diagnostics.isEmpty == true)
    }

    @Test(arguments: [
        "<!-- id: x -->\n\nText.\n",
        "<!-- id: x -->\n# Heading\n",
        "<!-- id: x -->\n> quote\n",
        "<!-- id: x -->\n[A](a.md) <!-- transclude -->\n",
        "Text.\n<!-- id: x -->\n"
    ])
    func danglingIDLinesWarn(source: String) {
        let result = self.markdown(source)
        #expect(result.diagnostics.map(\.severity) == [.warning])
        #expect(result.diagnostics.first?.message.contains("isn't directly above") == true)
    }

    @Test
    func idLineAndInlineCommentOnOneParagraphRepeat() {
        let result = self.markdown("<!-- id: a -->\nText <!-- id: b -->\n")
        #expect(self.ids(result.document.blocks) == [nil])
        #expect(result.diagnostics.first?.message.contains("repeated paragraph id comment") == true)
    }

    @Test
    func strayCommentsElsewhereStayRaw() throws {
        let result = self.markdown("# Title <!-- id: x --> tail\n\n*em <!-- transclude -->*\n")
        guard case .heading(let heading) = result.document.blocks[0], case .paragraph(let paragraph) = result.document.blocks[1] else {
            Issue.record("expected a heading and a paragraph")
            return
        }
        #expect(heading.title.contains(.raw(RawInline(format: .markdown, text: "<!-- id: x -->", span: nil))) == false)
        #expect(heading.title.count == 3)
        guard case .emphasis(let children) = paragraph.inlines[0], case .raw(let raw) = children[1] else {
            Issue.record("expected emphasis around a raw marker")
            return
        }
        #expect(raw.text == "<!-- transclude -->")
    }

    // MARK: - Transclusions

    @Test
    func orgTransclusionBlock() throws {
        let result = self.org("#+TRANSCLUDE: [[file:a.org::*H][A]] :only-contents :lines 3-5 :intertext-display excerpt 20 :level 2 :exclude-elements \"x y\"\n")
        let transclusion = try #require(self.transclusion(result))
        #expect(transclusion.link.address == .path("a.org", anchor: .headingTitle("H")))
        #expect(transclusion.displayMode == .excerpt(maxLength: 20))
        #expect(transclusion.selection == TransclusionSelection(omitsHeadingLine: true, lines: 3 ... 5))
        #expect(result.diagnostics.isEmpty == true)
    }

    @Test
    func orgTransclusionWithoutALinkStaysRaw() {
        let result = self.org("#+TRANSCLUDE: nothing\n")
        #expect(result.document.blocks == [.raw(RawBlock(format: .org, text: "#+TRANSCLUDE: nothing", span: result.document.blocks.first?.span))])
        #expect(result.diagnostics.first?.message.contains("needs a link") == true)
    }

    @Test
    func markdownTransclusionParagraph() throws {
        let result = self.markdown("[Rule](id:5d1e)  <!-- transclude block-quote lines 2-4 -->\n")
        let transclusion = try #require(self.transclusion(result))
        #expect(transclusion.link.address == .id("5d1e"))
        #expect(transclusion.displayMode == .blockQuote)
        #expect(transclusion.selection.lines == 2 ... 4)
    }

    @Test
    func markdownTransclusionInsideAListItem() throws {
        let result = self.markdown("- [A](a.md) <!-- transclude -->\n")
        guard case .list(let list) = try #require(result.document.blocks.first), case .transclusion = list.items[0].blocks[0] else {
            Issue.record("expected a transclusion in the item")
            return
        }
    }

    @Test(arguments: [
        ("inline", TransclusionDisplayMode.inline),
        ("full", .full),
        ("excerpt", .excerpt(maxLength: nil)),
        ("excerpt 0", .excerpt(maxLength: nil))
    ])
    func markdownDisplayWords(options: String, expected: TransclusionDisplayMode) throws {
        let result = self.markdown("[A](a.md) <!-- transclude \(options) -->\n")
        #expect(try #require(self.transclusion(result)).displayMode == expected)
    }

    @Test(arguments: [
        ("[A](a.md) <!-- transclude bogus lines 5-3 lines -->", ["bogus", "lines", "5-3", "lines"]),
        ("[A](a.md) <!-- transclude lines x-y -->", ["lines", "x-y"])
    ])
    func markdownUnsupportedOptionsWarn(source: String, unsupported: [String]) {
        let result = self.markdown(source)
        #expect(result.diagnostics.map(\.message) == unsupported.map { "unsupported transclusion option '\($0)'" })
    }

    @Test
    func orgIntertextDisplayNeedsAWord() {
        let result = self.org("#+TRANSCLUDE: [[id:x]] :intertext-display\n")
        #expect(result.diagnostics.map(\.message) == ["unsupported transclusion option ':intertext-display'"])
    }

    @Test
    func orgTransclusionIsNotMetadata() {
        #expect(self.org("#+TRANSCLUDE: [[id:x]]\n").document.metadata.fields.isEmpty == true)
    }
}
