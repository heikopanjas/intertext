import Foundation
import IntertextCore
import IntertextEditor
import IntertextHost
import IntertextIndex
import IntertextText
import IntertextWorkspace
import Testing

/// Texts that Swift compares as equal although their files differ.
struct ExactBytesTests {

    private static let note = LiveFixture.url("note.md")
    /// Two spellings each: with the same number of bytes, and with another one.
    private static let spellings = [("\u{E9}a\u{301}\n", "e\u{301}\u{E1}\n"), ("\u{E9}\n", "e\u{301}\n"), ("e\u{301}\n", "\u{E9}\n")]

    private static func bytes(_ live: LiveWorkspace) -> [UInt8]? {
        return live.session.documents[Self.note].map { Array($0.text.string.utf8) }
    }

    private static func open(_ text: String) throws -> LiveWorkspace {
        var live = LiveFixture.live()
        try live.open(Self.note, text: text, version: LiveFixture.v1)
        return live
    }

    /// Replaces the whole text.
    private static func write(_ text: String, into live: inout LiveWorkspace) throws -> Void {
        let document = try #require(live.session.documents[Self.note])
        _ = try live.apply([Transaction(document: Self.note, expectedRevision: document.revision, replacements: [TextReplacement(range: 0 ..< document.text.utf8Count, text: text)])])
    }

    @Test(arguments: Self.spellings)
    func anotherSpellingIsAnUnsavedEdit(disk: String, edited: String) throws {
        try #require(disk == edited)
        var live = try Self.open(disk)
        try Self.write(edited, into: &live)
        #expect(live.isDirty(Self.note) == true)
        let journal = try #require(live.recoveryJournal(for: Self.note))
        #expect(journal.recoveredText(from: disk).map { Array($0.utf8) } == Array(edited.utf8))
        #expect(journal.recoveredText(from: edited) == nil)
        // The file still has the other bytes, so this isn't the unsaved text.
        #expect(try live.fileChanged(at: Self.note, text: disk, version: LiveFixture.v1) == .conflict)
        #expect(live.resolveConflict(in: Self.note, keepingEdits: true).isEmpty == true)
        let request = try #require(live.saveRequest(for: Self.note))
        #expect(Array(request.text.string.utf8) == Array(edited.utf8))
        live.didSave(request, version: LiveFixture.v2)
        #expect(live.isDirty(Self.note) == false)
        try Self.write(disk, into: &live)
        #expect(live.isDirty(Self.note) == true)
        // Only the very bytes of the file are clean again.
        try Self.write(edited, into: &live)
        #expect(live.isDirty(Self.note) == false)
    }

    @Test(arguments: Self.spellings)
    func anotherSpellingOnDiskIsAChange(disk: String, changed: String) throws {
        var live = try Self.open(disk)
        guard case .reloaded(let changes) = try live.fileChanged(at: Self.note, text: changed, version: LiveFixture.v2) else {
            Issue.record("expected a reload")
            return
        }
        #expect(changes.count == 1)
        #expect(Self.bytes(live) == Array(changed.utf8))
        #expect(live.isDirty(Self.note) == false)
        #expect(live.recoveryJournal(for: Self.note)?.baseDigest == RecoveryJournal.digest(of: changed))
    }

    /// Without a file the text counts as unsaved, whatever it is, and a file with another spelling is another text.
    @Test
    func aNewFileWithAnotherSpellingIsAConflict() throws {
        var live = LiveFixture.live()
        try live.open(Self.note, text: "\u{E9}\n", version: nil)
        #expect(try live.fileChanged(at: Self.note, text: "e\u{301}\n", version: LiveFixture.v1) == .conflict)
        #expect(try live.fileChanged(at: Self.note, text: "\u{E9}\n", version: LiveFixture.v2) == .unchanged)
        #expect(live.isDirty(Self.note) == false)
    }

    /// The edits are gone or given up, so the index has what is on disk, not what was there before.
    @Test(arguments: [true, false])
    func closingWithAConflictIndexesTheFile(isUndone: Bool) throws {
        var live = try Self.open("# Old\n")
        let view = try live.openView(on: Self.note)
        _ = try live.perform(.type("x"), in: view)
        #expect(try live.fileChanged(at: Self.note, text: "# New\n", version: LiveFixture.v2) == .conflict)
        if isUndone == true {
            _ = try live.perform(.undo, in: view)
            #expect(live.isDirty(Self.note) == false)
            #expect(live.conflict(in: Self.note) != nil)
        }
        live.close(Self.note)
        #expect(live.workspace.files[FileKey(root: "notes", path: "note.md")]?.tree.source == "# New\n")
        #expect(live.diskVersion(of: Self.note) == LiveFixture.v2)
    }

    /// Also when the note had no copy on disk before the one in conflict.
    @Test
    func closingANewFileInConflictIndexesTheOtherOne() throws {
        var live = LiveFixture.live()
        try live.open(Self.note, text: "# Mine\n", version: nil)
        _ = try live.fileChanged(at: Self.note, text: "# Theirs\n", version: LiveFixture.v1)
        live.close(Self.note)
        #expect(live.workspace.files[FileKey(root: "notes", path: "note.md")]?.tree.source == "# Theirs\n")
    }
}
