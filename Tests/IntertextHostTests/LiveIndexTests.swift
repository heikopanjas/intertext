import Foundation
import IntertextCore
import IntertextEditor
import IntertextHost
import IntertextIndex
import IntertextText
import IntertextWorkspace
import Testing

/// The index following edits, and engine edits as revision-checked change sets.
struct LiveIndexTests {

    private static let alpha = LiveFixture.url("a.md")
    private static let reader = LiveFixture.url("b.md")

    /// `a.md` open with a heading `Alpha`, and `b.md` on disk linking to it.
    private func live() throws -> LiveWorkspace {
        var live = LiveFixture.live()
        try live.open(Self.alpha, text: "---\nid: a\n---\n# Alpha\n", version: LiveFixture.v1)
        #expect(try live.fileChanged(at: Self.reader, text: "[x](a.md#alpha)\n", version: LiveFixture.v1) == .indexed)
        return live
    }

    @Test
    func editsReachTheIndexWhenItUpdates() throws {
        var live = try self.live()
        #expect(live.workspace.index.brokenLinks.isEmpty == true)
        _ = try live.apply([Transaction(document: Self.alpha, expectedRevision: .initial, replacements: [TextReplacement(range: 16 ..< 21, text: "Beta")])])
        #expect(live.pendingIndexUpdates == [Self.alpha])
        #expect(live.workspace.index.brokenLinks.isEmpty == true)

        #expect(live.updateIndex() == [Self.alpha])
        #expect(live.pendingIndexUpdates.isEmpty == true)
        #expect(live.workspace.index.brokenLinks.map(\.target) == [.unresolved(.anchorNotFound)])
    }

    @Test
    func deletedTargetsAreReported() throws {
        var live = try self.live()
        live.close(Self.alpha)
        #expect(try live.fileRemoved(at: Self.alpha) == .removed)
        #expect(live.workspace.index.brokenLinks.map(\.target) == [.unresolved(.notFound)])
        #expect(live.diskVersion(of: Self.alpha) == nil)
        #expect(throws: HostError.outsideRoots(URL(fileURLWithPath: "/tmp/a.md"))) {
            try live.fileRemoved(at: URL(fileURLWithPath: "/tmp/a.md"))
        }
        #expect(throws: HostError.outsideRoots(URL(fileURLWithPath: "/tmp/a.md"))) {
            try live.fileChanged(at: URL(fileURLWithPath: "/tmp/a.md"), text: "", version: LiveFixture.v1)
        }
        #expect(throws: HostError.workspace(.unsupportedFormat(FileKey(root: "notes", path: "a.png")))) {
            try live.fileChanged(at: LiveFixture.url("a.png"), text: "", version: LiveFixture.v1)
        }
    }

    @Test
    func staleChangeSetsAreRejectedUntilTheIndexCatchesUp() throws {
        var live = try self.live()
        let fresh = LiveFixture.url("c.md")
        try live.open(fresh, text: "# C\n", version: LiveFixture.v1)
        let insertions = try live.idInsertionChanges()
        #expect(insertions.transactions == [Transaction(document: fresh, expectedRevision: .initial, replacements: [TextReplacement(range: 0 ..< 0, text: "---\nid: new-2\n---\n")])])
        #expect(
            insertions.closedFileEdits == [
                ClosedFileEdit(file: Self.reader, expectedVersion: LiveFixture.v1, replacements: [TextReplacement(range: 0 ..< 0, text: "---\nid: new-1\n---\n")])
            ])
        #expect(insertions.closedFileEdits.first?.applied(to: "[x](a.md#alpha)\n") == "---\nid: new-1\n---\n[x](a.md#alpha)\n")
        #expect(ClosedFileEdit(file: Self.reader, expectedVersion: nil, replacements: [TextReplacement(range: 5 ..< 6, text: "")]).applied(to: "abc") == nil)

        let view = try live.openView(on: fresh)
        _ = try live.perform(.type("x"), in: view)
        #expect(throws: EditError.staleRevision(fresh, expected: .initial, current: SourceRevision(1))) {
            try live.apply(insertions.transactions)
        }
        live.updateIndex()
        let current = try live.idInsertionChanges()
        _ = try live.apply(current.transactions)
        #expect(live.session.documents[fresh]?.text.string == "---\nid: new-2\n---\nx# C\n")
        live.updateIndex()
        #expect(try live.idInsertionChanges().transactions.isEmpty == true)
    }

    @Test
    func changeSetsGroupEditsByFile() throws {
        let live = try self.live()
        let key = FileKey(root: "notes", path: "a.md")
        let edits = [
            FileEdit(file: key, edit: SourceEdit(range: SourceSpan(start: .start, end: .start), replacement: "1")),
            FileEdit(file: FileKey(root: "other", path: "z.md"), edit: SourceEdit(range: SourceSpan(start: .start, end: .start), replacement: "2")),
            FileEdit(file: key, edit: SourceEdit(range: SourceSpan(start: .start, end: .start), replacement: "3"))
        ]
        let changeSet = try live.changeSet(for: edits)
        #expect(changeSet.transactions.map(\.replacements.count) == [2])
        #expect(changeSet.closedFileEdits.map(\.file) == [LiveFixture.url("z.md", in: LiveFixture.other)])
        #expect(changeSet.closedFileEdits.first?.expectedVersion == nil)
        #expect(throws: HostError.unknownRoot("nope")) {
            try live.changeSet(for: [FileEdit(file: FileKey(root: "nope", path: "a.md"), edit: edits[0].edit)])
        }
    }
}
