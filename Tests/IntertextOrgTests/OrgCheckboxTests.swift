import IntertextCore
import Testing

@testable import IntertextOrg

/// Checkboxes after list markers and statistics cookies in headings and list items.
struct OrgCheckboxTests {
    private static let fixtures: [String] = [
        "- [ ] Milk", "- [X] Bread", "- [x] Bread", "- [-] Groceries", "- [ ]", "1. [ ] first", "- [ ] Milk\n  more",
        "- [-] Groceries [1/2]\n  - [X] Bread\n  - [ ] Milk", "- [2/3] Groceries", "- Groceries [66%]\n  wrapped", "- Groceries [%]  ",
        "* Groceries [1/3]", "* TODO [1/3] Groceries :home:", "* [/]", "* Groceries [50%] :home:", "- [ ]Milk", "- [?] Milk"
    ]

    func tree(_ source: String) -> OrgSyntaxTree {
        return OrgParser().syntaxTree(source)
    }

    func list(_ source: String) -> OrgList? {
        guard case .list(let list) = self.tree(source).nodes.first else {
            return nil
        }
        return list
    }

    func firstList(_ source: String) throws -> OrgList {
        return try #require(self.list(source))
    }

    func heading(_ source: String) throws -> OrgHeading {
        guard case .heading(let heading) = self.tree(source).nodes.first else {
            return try #require(nil as OrgHeading?)
        }
        return heading
    }

    func paragraphText(_ item: OrgListItem) -> [String] {
        return item.blocks.compactMap { node in
            guard case .paragraph(let paragraph) = node else {
                return nil
            }
            return paragraph.inlines.map(Self.text).joined()
        }
    }

    static func text(_ inline: OrgInline) -> String {
        switch inline {
            case .text(let text):
                return text.text
            case .emphasis(let emphasis):
                return emphasis.children.map(Self.text).joined()
            case .link(let link):
                return link.target
            case .literal(let literal):
                return literal.text
        }
    }

    @Test(arguments: Self.fixtures)
    func sourceSurvivesExactly(source: String) {
        #expect(self.tree(source).reconstructedSource == source)
    }

    @Test(arguments: [("- [ ] Milk", CheckboxState.unchecked), ("- [X] Milk", .checked), ("- [x] Milk", .checked), ("- [-] Milk", .partial)])
    func checkboxesAreRead(source: String, state: CheckboxState) throws {
        let item = try self.firstList(source).items[0]
        #expect(item.checkbox == state)
        let span = try #require(item.checkboxSpan)
        #expect(self.tree(source).text(of: span) == source.dropFirst(2).prefix(3))
        #expect(self.paragraphText(item) == ["Milk"])
    }

    @Test(arguments: ["- [ ]Milk", "- [?] Milk", "- Milk", "- [ ", "- []"])
    func otherBracketsAreText(source: String) throws {
        let item = try self.firstList(source).items[0]
        #expect(item.checkbox == nil)
        #expect(item.checkboxSpan == nil)
    }

    @Test func emptyCheckboxItemHasNoParagraph() throws {
        let item = try self.firstList("- [ ]").items[0]
        #expect(item.checkbox == .unchecked)
        #expect(item.blocks.isEmpty == true)
    }

    @Test func orderedItemsTakeCheckboxesToo() throws {
        let item = try self.firstList("1.  [X]  done").items[0]
        #expect(item.checkbox == .checked)
        #expect(self.paragraphText(item) == ["done"])
    }

    @Test func leadingCookieIsLeftOutOfTheText() throws {
        let source = "- [ ] [2/3] Groceries"
        let item = try self.firstList(source).items[0]
        #expect(item.progress?.kind == .fraction)
        #expect(self.tree(source).text(of: try #require(item.progress?.span)) == "[2/3]")
        #expect(self.paragraphText(item) == ["Groceries"])
    }

    @Test func trailingCookieIsLeftOutAndContinuationLinesKeepTheirPlace() throws {
        let source = "- Groceries [66%]\n  for the weekend"
        let item = try self.firstList(source).items[0]
        #expect(item.progress?.kind == .percent)
        #expect(self.tree(source).text(of: try #require(item.progress?.span)) == "[66%]")
        guard case .paragraph(let paragraph) = try #require(item.blocks.first) else {
            Issue.record("expected a paragraph")
            return
        }
        #expect(self.tree(source).text(of: paragraph.span) == "Groceries [66%]\n  for the weekend")
        #expect(paragraph.inlines.map(Self.text) == ["Groceries", "\n  for the weekend"])
        for case .text(let text) in paragraph.inlines {
            #expect(self.tree(source).text(of: text.span).map(String.init) == text.text)
        }
    }

    @Test func trailingCookieWithoutContinuationKeepsOnlyTheHead() throws {
        let item = try self.firstList("- Groceries [1/2]").items[0]
        #expect(self.paragraphText(item) == ["Groceries"])
    }

    @Test func cookieAloneIsOnlyACookie() throws {
        let item = try self.firstList("- [ ] [%]").items[0]
        #expect(item.progress?.kind == .percent)
        #expect(item.blocks.isEmpty == true)
    }

    @Test func cookieInTheMiddleStaysText() throws {
        let item = try self.firstList("- Buy [1/2] things").items[0]
        #expect(item.progress == nil)
        #expect(self.paragraphText(item) == ["Buy [1/2] things"])
    }

    @Test func nestedItemsCarryTheirOwnCheckboxes() throws {
        let item = try self.firstList("- [-] Groceries [1/2]\n  - [X] Bread\n  - [ ] Milk").items[0]
        #expect(item.checkbox == .partial)
        #expect(item.progress?.kind == .fraction)
        guard case .list(let nested) = try #require(item.blocks.last) else {
            Issue.record("expected a nested list")
            return
        }
        #expect(nested.items.map(\.checkbox) == [.checked, .unchecked])
    }

    @Test(arguments: [
        ("* Groceries [1/3]", "Groceries", ProgressCookie.Kind.fraction), ("* TODO [1/3] Groceries :home:", "Groceries", .fraction),
        ("* Groceries [50%] :home:", "Groceries", .percent), ("* [/]", "", .fraction), ("* [%] :home:", "", .percent)
    ])
    func headingCookiesAreLeftOutOfTheTitle(source: String, title: String, kind: ProgressCookie.Kind) throws {
        let heading = try self.heading(source)
        #expect(heading.progress?.kind == kind)
        #expect(heading.title.map(Self.text).joined() == title)
        #expect(self.tree(source).text(of: heading.titleSpan).map(String.init) == title)
        #expect(self.tree(source).text(of: try #require(heading.progress?.span)).map { ProgressCookie.kind(of: $0) } == kind)
    }

    @Test(arguments: ["* Buy [1/2] things", "* Plain title", "*  Spaced  ", "* :home:"])
    func headingsWithoutCookieKeepTheirTitle(source: String) throws {
        let heading = try self.heading(source)
        #expect(heading.progress == nil)
    }

    @Test func spacedTitleKeepsItsSpacesWithoutCookie() throws {
        let heading = try self.heading("*  Spaced  ")
        #expect(self.tree("*  Spaced  ").text(of: heading.titleSpan) == " Spaced  ")
    }
}
