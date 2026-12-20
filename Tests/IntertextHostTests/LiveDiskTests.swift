import Foundation
import IntertextCore
import IntertextEditor
import IntertextHost
import IntertextIndex
import IntertextText
import Testing

/// Load, save, dirty state, and changes on disk.
struct LiveDiskTests {

    private static let note = LiveFixture.url("note.md")

    private func live(_ text: String = "one\ntwo\nthree\n") throws -> (LiveWorkspace, ViewID) {
        var live = LiveFixture.live()
        try live.open(Self.note, text: text, version: LiveFixture.v1)
        let view = try live.openView(on: Self.note)
        return (live, view)
    }

    @Test(arguments: ["a\r\nb\tc  \r\nno final newline", "", "\n\n\n", "mixed\rline\r\nends\n"])
    func savingWritesTheExactText(text: String) throws {
        var live = LiveFixture.live()
        let file = LiveFixture.url("exact.txt")
        try live.open(file, text: text, version: LiveFixture.v1)
        let request = try #require(live.saveRequest(for: file))
        #expect(request.text.string == text)
        #expect(request.expectedVersion == LiveFixture.v1)
        #expect(request.revision == .initial)
        #expect(live.isDirty(file) == false)
    }

    @Test
    func dirtyStateFollowsTheSavedText() throws {
        var (live, view) = try self.live()
        _ = try live.perform(.type("x"), in: view)
        #expect(live.isDirty(Self.note) == true)
        _ = try live.perform(.undo, in: view)
        #expect(live.isDirty(Self.note) == false)

        _ = try live.perform(.type("a"), in: view)
        let request = try #require(live.saveRequest(for: Self.note))
        _ = try live.perform(.move(.documentEnd, extending: false), in: view)
        _ = try live.perform(.type("b"), in: view)
        live.didSave(request, version: LiveFixture.v2)
        #expect(live.isDirty(Self.note) == true)
        #expect(live.diskVersion(of: Self.note) == LiveFixture.v2)
        let journal = try #require(live.recoveryJournal(for: Self.note))
        #expect(journal.entries.count == 1)
        #expect(journal.recoveredText(from: "aone\ntwo\nthree\n") == "aone\ntwo\nthree\nb")

        let rest = try #require(live.saveRequest(for: Self.note))
        live.didSave(rest, version: DiskVersion("v3"))
        #expect(live.isDirty(Self.note) == false)
        #expect(live.recoveryJournal(for: Self.note)?.entries.isEmpty == true)
    }

    @Test
    func aCleanDocumentReloadsAMinimalChange() throws {
        var (live, view) = try self.live()
        _ = try live.perform(.move(.documentEnd, extending: false), in: view)
        let result = try live.fileChanged(at: Self.note, text: "one\n2\nthree\n", version: LiveFixture.v2)
        guard case .reloaded(let changes) = result else {
            Issue.record("expected a reload")
            return
        }
        #expect(changes.map(\.replacements) == [[TextReplacement(range: 4 ..< 7, text: "2")]])
        #expect(live.session.views[view]?.selections.map(\.head) == [12])
        #expect(live.isDirty(Self.note) == false)
        #expect(live.diskVersion(of: Self.note) == LiveFixture.v2)
        #expect(live.recoveryJournal(for: Self.note)?.entries.isEmpty == true)
        #expect(live.pendingIndexUpdates == [Self.note])
        // Undo brings back the earlier disk text, which is then unsaved.
        _ = try live.perform(.undo, in: view)
        #expect(live.isDirty(Self.note) == true)
    }

    @Test
    func theSameTextMarksTheDocumentSaved() throws {
        var (live, view) = try self.live()
        _ = try live.perform(.type("x"), in: view)
        let text = try #require(live.session.documents[Self.note]?.text.string)
        #expect(try live.fileChanged(at: Self.note, text: text, version: LiveFixture.v2) == .unchanged)
        #expect(live.isDirty(Self.note) == false)
        #expect(live.recoveryJournal(for: Self.note)?.entries.isEmpty == true)
    }

    @Test
    func unsavedEditsAreNeverOverwritten() throws {
        var (live, view) = try self.live()
        _ = try live.perform(.type("mine "), in: view)
        #expect(try live.fileChanged(at: Self.note, text: "theirs\n", version: LiveFixture.v2) == .conflict)
        #expect(live.session.documents[Self.note]?.text.string == "mine one\ntwo\nthree\n")
        #expect(live.conflict(in: Self.note) == DiskConflict(text: "theirs\n", version: LiveFixture.v2))
        #expect(live.diskVersion(of: Self.note) == LiveFixture.v1)

        #expect(live.resolveConflict(in: Self.note, keepingEdits: true).isEmpty == true)
        #expect(live.conflict(in: Self.note) == nil)
        #expect(live.isDirty(Self.note) == true)
        #expect(live.diskVersion(of: Self.note) == LiveFixture.v2)
        #expect(live.recoveryJournal(for: Self.note)?.recoveredText(from: "theirs\n") == "mine one\ntwo\nthree\n")
        #expect(live.resolveConflict(in: Self.note, keepingEdits: true).isEmpty == true)
    }

    @Test
    func takingTheDiskTextIsOneUndoableChange() throws {
        var (live, view) = try self.live()
        _ = try live.perform(.type("mine "), in: view)
        _ = try live.fileChanged(at: Self.note, text: "theirs\n", version: LiveFixture.v2)
        let changes = live.resolveConflict(in: Self.note, keepingEdits: false)
        #expect(changes.count == 1)
        #expect(live.session.documents[Self.note]?.text.string == "theirs\n")
        #expect(live.isDirty(Self.note) == false)
        #expect(live.conflict(in: Self.note) == nil)
        _ = try live.perform(.undo, in: view)
        #expect(live.session.documents[Self.note]?.text.string == "mine one\ntwo\nthree\n")
    }

    @Test
    func removingAnOpenFileKeepsItUnsaved() throws {
        var (live, _) = try self.live()
        #expect(try live.fileRemoved(at: Self.note) == .removedWhileOpen)
        #expect(live.isDirty(Self.note) == true)
        #expect(live.saveRequest(for: Self.note)?.expectedVersion == nil)
        #expect(live.diskVersion(of: Self.note) == nil)
        let journal = try #require(live.recoveryJournal(for: Self.note))
        #expect(journal.baseText == "one\ntwo\nthree\n")
        #expect(journal.recoveredText(from: "anything") == "one\ntwo\nthree\n")
        #expect(live.workspace.files[FileKey(root: "notes", path: "note.md")] != nil)
    }

    @Test
    func aSaveAfterClosingIsIgnored() throws {
        var (live, _) = try self.live()
        let request = try #require(live.saveRequest(for: Self.note))
        live.close(Self.note)
        live.didSave(request, version: LiveFixture.v2)
        #expect(live.diskVersion(of: Self.note) == LiveFixture.v1)
    }
}
