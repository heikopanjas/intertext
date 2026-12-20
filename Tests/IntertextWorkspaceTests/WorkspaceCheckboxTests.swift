import IntertextCore
import IntertextIndex
import Testing

@testable import IntertextWorkspace

/// Toggling checkboxes, with parents and statistics cookies following in org files.
struct WorkspaceCheckboxTests {
    static let org = FileKey(root: "notes", path: "list.org")
    static let markdown = FileKey(root: "notes", path: "list.md")

    static let groceries = """
        :PROPERTIES:
        :ID: groceries
        :END:
        * Groceries [2/3]
        - [X] Bread
        - [X] Milk
        - [-] Fruit [1/2]
          - [X] Apples
          - [-] Berries
            - [X] Strawberries
            - [ ] Blueberries
        * Other [0%]
        - [ ] Elsewhere

        """

    func workspace(_ source: String, as file: FileKey = Self.org) throws -> Workspace {
        var workspace = Workspace()
        try workspace.update(file: file, source: source)
        return workspace
    }

    /// The source after toggling the item on the line containing `marker`.
    func toggled(_ source: String, at marker: String, as file: FileKey = Self.org) throws -> String {
        let edit = try self.workspace(source, as: file).toggleCheckbox(in: file, at: try #require(self.offset(of: marker, in: source)))
        #expect(edit.file == file)
        return try #require(edit.edit.applied(to: source))
    }

    func offset(of marker: String, in source: String) -> Int? {
        return source.range(of: marker).map { source.utf8.distance(from: source.startIndex, to: $0.lowerBound) }
    }

    @Test func lastOpenChildChecksBothParentsAndRecountsTheCookies() throws {
        let result = try self.toggled(Self.groceries, at: "Blueberries")
        #expect(
            result
                == Self.groceries
                .replacingOccurrences(of: "* Groceries [2/3]", with: "* Groceries [3/3]")
                .replacingOccurrences(of: "- [-] Fruit [1/2]", with: "- [X] Fruit [2/2]")
                .replacingOccurrences(of: "- [-] Berries", with: "- [X] Berries")
                .replacingOccurrences(of: "- [ ] Blueberries", with: "- [X] Blueberries"))
    }

    @Test func theEditRunsFromTheFirstChangedByteToTheLast() throws {
        let edit = try self.workspace(Self.groceries).toggleCheckbox(in: Self.org, at: try #require(self.offset(of: "Blueberries", in: Self.groceries)))
        let first = try #require(self.offset(of: "[2/3]", in: Self.groceries))
        let last = try #require(self.offset(of: "[ ] Blueberries", in: Self.groceries)) + 3
        #expect(edit.edit.range.start.utf8Offset == first)
        #expect(edit.edit.range.end.utf8Offset == last)
    }

    @Test func uncheckingMakesParentsPartialOrUnchecked() throws {
        let partial = try self.toggled(Self.groceries, at: "Strawberries")
        #expect(partial.contains("- [ ] Strawberries") == true)
        #expect(partial.contains("- [ ] Berries") == true)
        #expect(partial.contains("- [-] Fruit [1/2]") == true)
        #expect(partial.contains("* Groceries [2/3]") == true)
        let source = "* List [1/1]\n- [X] Parent [100%]\n  - [X] Only\n"
        #expect(try self.toggled(source, at: "Only") == "* List [0/1]\n- [ ] Parent [0%]\n  - [ ] Only\n")
    }

    @Test func checkedParentBecomesPartial() throws {
        #expect(try self.toggled("- [X] P\n  - [X] a\n  - [X] b\n", at: "a") == "- [-] P\n  - [ ] a\n  - [X] b\n")
    }

    @Test func partialItemBecomesChecked() throws {
        #expect(try self.toggled("- [-] Item\n", at: "Item") == "- [X] Item\n")
    }

    @Test func parentsWithoutCheckboxOrCheckableChildrenOnlyRecount() throws {
        let source = "- Plain [/]\n  - [ ] One\n  - Two\n- [ ] Box\n  - no box\n"
        #expect(try self.toggled(source, at: "One") == "- Plain [1/1]\n  - [X] One\n  - Two\n- [ ] Box\n  - no box\n")
        #expect(try self.toggled(source, at: "Box") == "- Plain [/]\n  - [ ] One\n  - Two\n- [X] Box\n  - no box\n")
    }

    @Test func percentCookieWithoutCheckableChildrenReadsZero() throws {
        let source = "- [ ] Item [%]\n  - plain\n"
        let workspace = try self.workspace(source)
        let edit = try workspace.toggleCheckbox(in: Self.org, at: try #require(self.offset(of: "plain", in: source)))
        #expect(edit.edit.applied(to: source) == "- [X] Item [%]\n  - plain\n")
        let deep = "- Parent [%]\n  - plain\n    - [ ] deep\n"
        #expect(try self.toggled(deep, at: "deep") == "- Parent [0%]\n  - plain\n    - [X] deep\n")
        #expect(try self.toggled("* H [%]\n- [ ] A\n- [ ] B\n- [ ] C\n", at: "A") == "* H [33%]\n- [X] A\n- [ ] B\n- [ ] C\n")
    }

    @Test func headingCookieCountsOnlyItsOwnSection() throws {
        let result = try self.toggled(Self.groceries, at: "Elsewhere")
        #expect(result.contains("* Other [100%]") == true)
        #expect(result.contains("* Groceries [2/3]") == true)
    }

    @Test func listWithoutHeadingChangesOnlyItsItems() throws {
        #expect(try self.toggled("- [ ] Alone [/]\n", at: "Alone") == "- [X] Alone [/]\n")
    }

    @Test func markdownTogglesOnlyTheItem() throws {
        let source = "- [ ] Parent\n  - [ ] Child\n"
        #expect(try self.toggled(source, at: "Child", as: Self.markdown) == "- [ ] Parent\n  - [x] Child\n")
        #expect(try self.toggled("- [X] Done\n", at: "Done", as: Self.markdown) == "- [ ] Done\n")
    }

    @Test func offsetsOutsideCheckboxItemsThrow() throws {
        let workspace = try self.workspace("* Heading\n- plain\n\nText\n")
        for offset in [0, 12, 20] {
            #expect(throws: WorkspaceError.noCheckbox(Self.org, offset: offset)) {
                try workspace.toggleCheckbox(in: Self.org, at: offset)
            }
        }
        #expect(throws: WorkspaceError.unknownFile(Self.markdown)) {
            try workspace.toggleCheckbox(in: Self.markdown, at: 0)
        }
    }
}
