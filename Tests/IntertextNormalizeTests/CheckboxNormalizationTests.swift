import IntertextCore
import IntertextMarkdown
import IntertextOrg
import Testing

@testable import IntertextNormalize

/// Checkboxes and statistics cookies reach the document model outside the item and title text.
struct CheckboxNormalizationTests {
    func org(_ source: String) -> NormalizationResult {
        return Normalizer().normalize(org: OrgParser().syntaxTree(source))
    }

    func markdown(_ source: String) -> NormalizationResult {
        return Normalizer().normalize(markdown: MarkdownParser().syntaxTree(source))
    }

    func items(_ document: Document) throws -> [ListItem] {
        guard case .list(let list) = document.blocks.last else {
            return try #require(nil as [ListItem]?)
        }
        return list.items
    }

    @Test func orgItemsKeepCheckboxesAndCookiesOutOfTheirText() throws {
        let source = "- [-] Groceries [1/2]\n  - [X] Bread\n- [ ] Milk\n"
        let result = self.org(source)
        let items = try self.items(result.document)
        #expect(items.map(\.checkbox) == [.partial, .unchecked])
        #expect(items[0].progress?.kind == .fraction)
        #expect(items[0].checkboxSpan?.start.utf8Offset == 2)
        #expect(items[0].blocks.first == .paragraph(Paragraph(inlines: [.text("Groceries")], span: items[0].blocks.first?.span)))
        OriginVerifier(source).verify(result.document.blocks, result.origins)
    }

    @Test func orgHeadingKeepsItsCookieOutOfTheTitle() throws {
        let result = self.org("* TODO Groceries [2/3] :home:\n")
        guard case .heading(let heading) = try #require(result.document.blocks.first) else {
            Issue.record("expected a heading")
            return
        }
        #expect(heading.title == [.text("Groceries")])
        #expect(heading.progress?.kind == .fraction)
        #expect(heading.tags == ["home"])
    }

    @Test func markdownTaskItemsCarryCheckboxes() throws {
        let source = "- [x] Bread\n- [ ] Milk <!-- id: milk -->\n"
        let result = self.markdown(source)
        let items = try self.items(result.document)
        #expect(items.map(\.checkbox) == [.checked, .unchecked])
        #expect(items[1].id == "milk")
        #expect(items.allSatisfy { $0.progress == nil } == true)
        OriginVerifier(source).verify(result.document.blocks, result.origins)
    }

    @Test func taskListsAreEquivalentAcrossFormats() {
        let org = stripSpans(self.org("- [X] Bread\n- [ ] Milk\n").document)
        let markdown = stripSpans(self.markdown("- [x] Bread\n- [ ] Milk\n").document)
        #expect(org == markdown)
    }
}
