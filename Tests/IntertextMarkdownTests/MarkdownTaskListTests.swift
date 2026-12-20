import IntertextCore
import Testing

@testable import IntertextMarkdown

/// GitHub task list checkboxes after list markers.
struct MarkdownTaskListTests {
    func tree(_ source: String) -> MarkdownSyntaxTree {
        return MarkdownParser().syntaxTree(source)
    }

    func firstItem(_ source: String) throws -> MarkdownListItem {
        guard case .list(let list) = self.tree(source).nodes.first else {
            return try #require(nil as MarkdownListItem?)
        }
        return try #require(list.items.first)
    }

    @Test(arguments: ["- [ ] Milk", "- [x] Bread", "* [X] Bread", "1. [ ] first", "- [ ]", "- [ ] Milk\n  more", "- [-] Milk", "- [ ]Milk"])
    func sourceSurvivesExactly(source: String) {
        #expect(self.tree(source).reconstructedSource == source)
    }

    @Test(arguments: [("- [ ] Milk", CheckboxState.unchecked), ("- [x] Milk", .checked), ("+ [X] Milk", .checked), ("2. [ ] Milk", .unchecked)])
    func checkboxesAreRead(source: String, state: CheckboxState) throws {
        let item = try self.firstItem(source)
        #expect(item.checkbox == state)
        #expect(self.tree(source).text(of: try #require(item.checkboxSpan))?.count == 3)
        guard case .paragraph(let paragraph) = try #require(item.blocks.first) else {
            Issue.record("expected a paragraph")
            return
        }
        #expect(self.tree(source).text(of: paragraph.span) == "Milk")
    }

    @Test(arguments: ["- [-] Milk", "- [ ]Milk", "- Milk", "- [?] Milk", "- []"])
    func otherBracketsAreText(source: String) throws {
        #expect(try self.firstItem(source).checkbox == nil)
    }

    @Test func emptyTaskHasNoParagraph() throws {
        let item = try self.firstItem("- [ ]")
        #expect(item.checkbox == .unchecked)
        #expect(item.blocks.isEmpty == true)
    }
}
