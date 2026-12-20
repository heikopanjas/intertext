import IntertextCore
import Testing

@testable import IntertextOrg

/// Keywords, property drawers, and planning lines in the org syntax tree.
struct OrgMetadataParserTests {

    private func tree(_ source: String) -> OrgSyntaxTree {
        return OrgSyntaxTree(source: source, nodes: OrgBlockParser(configuration: .default).parse(source))
    }

    private func keywords(_ source: String) -> [OrgKeyword] {
        return self.tree(source).nodes.compactMap { node in
            if case .keyword(let keyword) = node {
                return keyword
            }
            return nil
        }
    }

    private func headings(_ source: String) -> [OrgHeading] {
        return self.tree(source).nodes.compactMap { node in
            if case .heading(let heading) = node {
                return heading
            }
            return nil
        }
    }

    private func fileDrawer(_ source: String) -> OrgPropertyDrawer? {
        guard case .propertyDrawer(let drawer)? = self.tree(source).nodes.first(where: { $0.isBlank == false }) else {
            return nil
        }
        return drawer
    }

    // MARK: - Keywords

    @Test
    func keywordKeyValueAndSpans() throws {
        let source = "  #+TITLE:   My Notes  \n"
        let tree = self.tree(source)
        guard case .keyword(let keyword) = tree.nodes[0] else {
            Issue.record("expected .keyword")
            return
        }
        #expect(keyword.key == "TITLE")
        #expect(keyword.value == "My Notes")
        #expect(tree.text(of: keyword.keySpan) == "TITLE")
        #expect(tree.text(of: try #require(keyword.valueSpan)) == "My Notes")
        #expect(tree.text(of: keyword.fullSpan) == source[...])
        #expect(keyword.isAttachedToNextElement == false)
    }

    @Test
    func keywordValueMayFollowTheColonDirectlyOrBeEmpty() {
        #expect(self.keywords("#+TITLE:Notes").first?.value == "Notes")
        let empty = self.keywords("#+STARTUP:").first
        #expect(empty?.value == "")
        #expect(empty?.valueSpan == nil)
    }

    @Test(arguments: ["#+BEGIN_QUOTE", "#+:", "#+ TITLE: x", "#+TITLE x"])
    func linesWithoutAKeyAndColonAreNotKeywords(source: String) {
        #expect(self.keywords(source).isEmpty == true)
    }

    @Test(arguments: ["NAME", "name", "CAPTION", "HEADER", "PLOT", "RESULTS", "ATTR_INTERTEXT", "attr_html"])
    func affiliatedKeys(key: String) {
        #expect(OrgKeyword.isAffiliated(key: key) == true)
    }

    @Test(arguments: ["TITLE", "AUTHOR", "ATTR", "STARTUP"])
    func documentKeys(key: String) {
        #expect(OrgKeyword.isAffiliated(key: key) == false)
    }

    @Test(arguments: ["Paragraph text.", "- list item", "1. ordered item", "#+BEGIN_SRC swift\nx\n#+END_SRC"])
    func affiliatedKeywordsAttachToTheElementDirectlyBelow(element: String) {
        let keywords = self.keywords("#+NAME: rules\n#+ATTR_INTERTEXT: :id 5d1e\n" + element)
        #expect(keywords.map(\.isAttachedToNextElement) == [true, true])
    }

    @Test(arguments: ["\nParagraph text.", "* Heading", "| a | table |", ""])
    func affiliatedKeywordsDoNotAttachAcrossBlankLinesHeadingsOrUnknownLines(next: String) {
        #expect(self.keywords("#+NAME: rules\n" + next).first?.isAttachedToNextElement == false)
    }

    @Test
    func aDocumentKeywordBetweenBreaksTheAttachment() {
        let keywords = self.keywords("#+NAME: early\n#+TITLE: Notes\n#+CAPTION: late\nParagraph.")
        #expect(keywords.map(\.isAttachedToNextElement) == [false, false, true])
    }

    @Test
    func keywordsEndAParagraph() {
        let nodes = self.tree("Paragraph.\n#+NAME: next\nNext.").nodes
        #expect(nodes.count == 3)
    }

    // MARK: - File-level property drawer

    @Test
    func fileDrawerPropertiesAndSpans() throws {
        let source = "\n:PROPERTIES:\n:ID:       3f2a\n:ROAM_ALIASES: \"Design\"\n:EMPTY:\n:END:\n#+TITLE: Notes\n"
        let tree = self.tree(source)
        let drawer = try #require(self.fileDrawer(source))
        #expect(drawer.properties.map(\.name) == ["ID", "ROAM_ALIASES", "EMPTY"])
        #expect(drawer.properties.map(\.value) == ["3f2a", "\"Design\"", ""])
        #expect(drawer.properties[2].valueSpan == nil)
        #expect(tree.text(of: drawer.properties[0].nameSpan) == "ID")
        #expect(tree.text(of: try #require(drawer.properties[0].valueSpan)) == "3f2a")
        #expect(tree.text(of: drawer.beginSpan) == ":PROPERTIES:")
        #expect(tree.text(of: drawer.endSpan) == ":END:")
        #expect(tree.text(of: drawer.fullSpan) == ":PROPERTIES:\n:ID:       3f2a\n:ROAM_ALIASES: \"Design\"\n:EMPTY:\n:END:\n")
    }

    @Test
    func drawerDelimitersAreCaseInsensitiveAndMayBeIndented() {
        #expect(self.fileDrawer("  :properties:\n  :ID: a\n  :end:  ") != nil)
    }

    @Test
    func emptyDrawerIsADrawer() {
        #expect(self.fileDrawer(":PROPERTIES:\n:END:")?.properties.isEmpty == true)
    }

    @Test(arguments: [
        "Text first.\n:PROPERTIES:\n:ID: a\n:END:",
        ":PROPERTIES:\n:ID: a",
        ":PROPERTIES:\n:ID: a\nnot a property\n:END:",
        ":PROPERTIES:\n:: a\n:END:",
        ":PROPERTIES:\n:ID a\n:END:",
        ":PROPERTIES:\n:ID:a\n:END:",
        ":PROPERTIES:\nID: a\n:END:"
    ])
    func malformedOrMisplacedDrawersStayUnknownLines(source: String) {
        let nodes = self.tree(source).nodes
        #expect(
            nodes.contains { node in
                if case .propertyDrawer = node {
                    return true
                }
                return false
            } == false)
    }

    // MARK: - Headings

    @Test
    func headingOwnsItsPlanningLineAndDrawer() throws {
        let source = "* TODO Ship\n  SCHEDULED: <2026-12-03 Thu>\n:PROPERTIES:\n:ID: 8c47\n:END:\nBody.\n"
        let tree = self.tree(source)
        let heading = try #require(self.headings(source).first)
        #expect(heading.planning?.text == "  SCHEDULED: <2026-12-03 Thu>")
        #expect(heading.propertyDrawer?.properties.first?.value == "8c47")
        #expect(tree.text(of: heading.span) == "* TODO Ship")
        #expect(tree.text(of: heading.fullSpan) == "* TODO Ship\n  SCHEDULED: <2026-12-03 Thu>\n:PROPERTIES:\n:ID: 8c47\n:END:\n")
        #expect(tree.nodes.count == 2)
    }

    @Test(arguments: ["DEADLINE: <2026-12-24>", "CLOSED: [2026-12-01]"])
    func otherPlanningKeywords(planning: String) {
        #expect(self.headings("* Task\n" + planning).first?.planning?.text == planning)
    }

    @Test
    func headingDrawerWithoutPlanning() {
        let heading = self.headings("* Notes\n:PROPERTIES:\n:CUSTOM_ID: notes\n:END:").first
        #expect(heading?.planning == nil)
        #expect(heading?.propertyDrawer?.properties.first?.name == "CUSTOM_ID")
    }

    @Test
    func drawerAfterABlankLineDoesNotBelongToTheHeading() {
        let source = "* Notes\n\n:PROPERTIES:\n:ID: a\n:END:"
        #expect(self.headings(source).first?.propertyDrawer == nil)
        #expect(self.fileDrawer(source) == nil)
    }

    @Test
    func planningLikeTextElsewhereIsAParagraph() {
        let nodes = self.tree("Text.\nSCHEDULED: <2026-12-03>").nodes
        guard case .paragraph = nodes[0] else {
            Issue.record("expected .paragraph")
            return
        }
        #expect(nodes.count == 1)
    }
}

extension OrgNode {
    fileprivate var isBlank: Bool {
        if case .blank = self {
            return true
        }
        return false
    }
}
