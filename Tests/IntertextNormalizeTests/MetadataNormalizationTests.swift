import IntertextCore
import IntertextMarkdown
import IntertextOrg
import Testing

@testable import IntertextNormalize

/// Document metadata, document IDs, heading IDs, and their diagnostics, in both formats.
struct MetadataNormalizationTests {

    private func org(_ source: String) throws -> NormalizationResult {
        return Normalizer().normalize(org: try OrgParser().parse(source))
    }

    private func markdown(_ source: String) throws -> NormalizationResult {
        return Normalizer().normalize(markdown: try MarkdownParser().parse(source))
    }

    private func headingIDs(_ document: Document) -> [String?] {
        return document.blocks.compactMap { block in
            if case .heading(let heading) = block {
                return heading.id
            }
            return nil
        }
    }

    // MARK: - org

    @Test
    func orgFileDrawerAndKeywordsFillIDAndMetadata() throws {
        let result = try self.org(":PROPERTIES:\n:ID: 3f2a\n:ROAM_ALIASES: Design\n:END:\n#+TITLE: Notes\n#+FileTags: a\n\nBody.\n")
        #expect(result.document.id == "3f2a")
        #expect(result.document.metadata.fields == ["roam_aliases": "Design", "title": "Notes", "filetags": "a"])
        #expect(result.diagnostics.isEmpty == true)
        #expect(result.document.blocks == [.paragraph(Paragraph(inlines: [.text("Body.")], span: result.document.blocks.first.flatMap(Self.paragraphSpan)))])
    }

    private static func paragraphSpan(_ block: Block) -> SourceSpan? {
        if case .paragraph(let paragraph) = block {
            return paragraph.span
        }
        return nil
    }

    @Test
    func orgLaterKeywordWithTheSameKeyWins() throws {
        #expect(try self.org("#+TITLE: First\n#+title: Second").document.metadata.fields == ["title": "Second"])
    }

    @Test
    func orgKeywordsAndDrawersAreNotBlocks() throws {
        let document = try self.org(":PROPERTIES:\n:END:\n#+TITLE: x\n#+NAME: rules\nParagraph.\n#+NAME: loose\n").document
        #expect(document.blocks.count == 1)
        #expect(document.metadata.fields == ["title": "x"])
    }

    @Test
    func orgHeadingIDComesFromItsDrawer() throws {
        let result = try self.org("* A\nSCHEDULED: <2026-12-03>\n:PROPERTIES:\n:ID: 8c47\n:CUSTOM_ID: a\n:END:\n* B\n")
        #expect(self.headingIDs(result.document) == ["8c47", nil])
        #expect(result.document.blocks.count == 2)
        #expect(result.document.id == nil)
    }

    @Test
    func orgInvalidIDIsAnErrorAndIgnored() throws {
        let result = try self.org(":PROPERTIES:\n:ID: has]bracket\n:END:\n")
        #expect(result.document.id == nil)
        #expect(result.diagnostics.map(\.severity) == [.error])
        #expect(result.diagnostics.first?.message.contains("invalid ID 'has]bracket' in file :ID: property") == true)
    }

    @Test
    func orgEmptyIDIsInvalid() throws {
        let result = try self.org("* H\n:PROPERTIES:\n:ID:\n:END:\n")
        #expect(self.headingIDs(result.document) == [nil])
        #expect(result.diagnostics.map(\.severity) == [.error])
    }

    @Test
    func orgRepeatedIDIsAnErrorAndIgnored() throws {
        let source = "* H\n:PROPERTIES:\n:ID: a\n:id: b\n:END:\n"
        let tree = try OrgParser().parse(source)
        let result = Normalizer().normalize(org: tree)
        #expect(self.headingIDs(result.document) == [nil])
        let diagnostic = try #require(result.diagnostics.first)
        #expect(diagnostic.message.contains("repeated heading :ID: property") == true)
        #expect(diagnostic.span.flatMap { tree.text(of: $0) } == "b")
    }

    // MARK: - Markdown

    @Test
    func markdownFrontMatterFillsIDAndMetadata() throws {
        let result = try self.markdown("---\nid: 3f2a\nTitle: Notes\ndraft: 'yes'\n---\n# H <!-- id: 8c47 -->\n")
        #expect(result.document.id == "3f2a")
        #expect(result.document.metadata.fields == ["title": "Notes", "draft": "yes"])
        #expect(self.headingIDs(result.document) == ["8c47"])
        #expect(result.diagnostics.isEmpty == true)
        #expect(result.document.blocks.count == 1)
    }

    @Test
    func markdownWithoutFrontMatterHasNoMetadata() throws {
        let document = try self.markdown("# H\n").document
        #expect(document.id == nil)
        #expect(document.metadata == Metadata())
    }

    @Test
    func markdownUnreadFrontMatterProducesNotes() throws {
        let source = "---\nauthors:\n  - Heiko\n- stray\ntitle: Notes\n---\n"
        let tree = try MarkdownParser().parse(source)
        let result = Normalizer().normalize(markdown: tree)
        #expect(result.document.metadata.fields == ["title": "Notes"])
        #expect(result.diagnostics.map(\.severity) == [.note, .note])
        #expect(result.diagnostics.compactMap { $0.span.flatMap { tree.text(of: $0) } } == ["- stray", "authors:\n  - Heiko"])
    }

    @Test
    func markdownNonScalarIDIsAnError() throws {
        let result = try self.markdown("---\nid: [a, b]\n---\n")
        #expect(result.document.id == nil)
        #expect(result.diagnostics.map(\.severity) == [.error])
        #expect(result.diagnostics.first?.message.contains("front matter id isn't a plain value") == true)
    }

    @Test
    func markdownEmptyIDPointsAtTheKey() throws {
        let tree = try MarkdownParser().parse("---\nid:\n---\n")
        let result = Normalizer().normalize(markdown: tree)
        #expect(result.document.id == nil)
        #expect(result.diagnostics.first?.span.flatMap { tree.text(of: $0) } == "id")
    }

    @Test
    func markdownRepeatedIDIsAnError() throws {
        let result = try self.markdown("---\nid: a\nID: b\n---\n")
        #expect(result.document.id == nil)
        #expect(result.diagnostics.first?.message.contains("repeated front matter id") == true)
    }

    @Test
    func markdownInvalidHeadingIDIsAnError() throws {
        let result = try self.markdown("# H <!-- id: a]b -->\n")
        #expect(self.headingIDs(result.document) == [nil])
        #expect(result.diagnostics.first?.message.contains("heading id comment") == true)
    }
}
