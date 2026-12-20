import Foundation
import IntertextCore
import IntertextHost
import IntertextIndex
import IntertextWorkspace
import Testing

/// A checkbox toggle reaches an open document as one revision-checked, undoable change.
struct LiveCheckboxTests {
    static let source = "* Week [0/2]\n- [ ] Plan\n- [-] Shop [1/2]\n  - [X] Bread\n  - [ ] Milk\n"

    @Test func toggleAppliesAndUndoesAsOneStep() throws {
        var live = LiveFixture.live()
        let url = LiveFixture.url("week.org")
        try live.open(url, text: Self.source, version: LiveFixture.v1)
        let view = try live.openView(on: url)
        let offset = Self.source.utf8.distance(from: Self.source.startIndex, to: try #require(Self.source.range(of: "Milk")).lowerBound)
        let edit = try live.workspace.toggleCheckbox(in: FileKey(root: "notes", path: "week.org"), at: offset)
        let changeSet = try live.changeSet(for: [edit])
        #expect(changeSet.transactions.count == 1)
        #expect(changeSet.closedFileEdits.isEmpty == true)
        let changes = try live.apply(changeSet.transactions)
        #expect(changes.count == 1)
        let expected = "* Week [1/2]\n- [ ] Plan\n- [X] Shop [2/2]\n  - [X] Bread\n  - [X] Milk\n"
        #expect(live.session.documents[url]?.text.string == expected)
        _ = try live.perform(.undo, in: view)
        #expect(live.session.documents[url]?.text.string == Self.source)
    }

    @Test func staleToggleIsRejected() throws {
        var live = LiveFixture.live()
        let url = LiveFixture.url("week.org")
        try live.open(url, text: Self.source, version: LiveFixture.v1)
        let view = try live.openView(on: url)
        let edit = try live.workspace.toggleCheckbox(in: FileKey(root: "notes", path: "week.org"), at: 15)
        _ = try live.perform(.type("x"), in: view)
        #expect(throws: (any Error).self) {
            try live.apply(try live.changeSet(for: [edit]).transactions)
        }
    }
}
