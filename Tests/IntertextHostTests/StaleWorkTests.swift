import Foundation
import IntertextCore
import IntertextEditor
import IntertextHost
import IntertextText
import Testing

/// Work that was prepared for a state that is gone: another opening of the file, or another version on disk.
struct StaleWorkTests {

    private static let note = LiveFixture.url("note.md")
    private static let other = LiveFixture.url("other.md")

    private static func transaction(_ url: URL, _ revision: SourceRevision, _ range: Range<Int>, _ text: String) -> Transaction {
        return Transaction(document: url, expectedRevision: revision, replacements: [TextReplacement(range: range, text: text)])
    }

    private static func text(_ live: LiveWorkspace, _ url: URL = Self.note) -> String? {
        return live.session.documents[url]?.text.string
    }

    @Test
    func anEditForAnEarlierOpeningIsRejected() throws {
        var live = LiveFixture.live()
        try live.open(Self.note, text: "ABC", version: LiveFixture.v1)
        try live.open(Self.other, text: "xyz", version: LiveFixture.v1)
        let old = try #require(live.session.documents[Self.note]?.revision)
        let stale = Self.transaction(Self.note, old, 1 ..< 2, "X")
        live.close(Self.note)
        try live.open(Self.note, text: "DEF", version: LiveFixture.v2)
        let current = try #require(live.session.documents[Self.note]?.revision)
        #expect(current > old)
        #expect(throws: EditError.staleRevision(Self.note, expected: old, current: current)) {
            try live.apply([stale])
        }
        // Together with one that fits, neither applies.
        let fitting = Self.transaction(Self.other, try #require(live.session.documents[Self.other]?.revision), 0 ..< 1, "!")
        #expect(throws: EditError.staleRevision(Self.note, expected: old, current: current)) {
            try live.apply([fitting, stale])
        }
        #expect(Self.text(live) == "DEF")
        #expect(Self.text(live, Self.other) == "xyz")
        #expect(live.isDirty(Self.note) == false)
        // The new opening works as any other.
        _ = try live.apply([Self.transaction(Self.note, current, 1 ..< 2, "X")])
        #expect(Self.text(live) == "DXF")
        #expect(live.isDirty(Self.note) == true)
        live.updateIndex()
        #expect(live.recoveryJournal(for: Self.note)?.recoveredText(from: "DEF") == "DXF")
    }

    /// A document that brings a later revision keeps it.
    @Test
    func laterRevisionsStay() throws {
        var session = EditingSession()
        let identity = SourceIdentity(uri: Self.note, format: .markdown, language: nil)
        try session.open(SourceDocument(identity: identity, text: TextSnapshot("a"), revision: SourceRevision(7)))
        #expect(session.documents[Self.note]?.revision == SourceRevision(7))
        session.close(Self.note)
        session.close(Self.note)
        try session.open(SourceDocument(identity: identity, text: TextSnapshot("a")))
        #expect(session.documents[Self.note]?.revision == SourceRevision(8))
        session.close(Self.note)
        try session.open(SourceDocument(identity: identity, text: TextSnapshot("a"), revision: SourceRevision(20)))
        #expect(session.documents[Self.note]?.revision == SourceRevision(20))
    }

    private static func edited() throws -> (LiveWorkspace, ViewID) {
        var live = LiveFixture.live()
        try live.open(Self.note, text: "one\n", version: LiveFixture.v1)
        let view = try live.openView(on: Self.note)
        _ = try live.perform(.type("a"), in: view)
        return (live, view)
    }

    @Test
    func aSaveCountsOnceAndNotAfterANewerChange() throws {
        var (live, view) = try Self.edited()
        let request = try #require(live.saveRequest(for: Self.note))
        #expect(live.didSave(request, version: LiveFixture.v2) == true)
        _ = try live.perform(.type("b"), in: view)
        #expect(try live.fileChanged(at: Self.note, text: "theirs\n", version: DiskVersion("v3")) == .conflict)
        // The same completion again must not end the conflict.
        #expect(live.didSave(request, version: LiveFixture.v2) == false)
        #expect(live.conflict(in: Self.note)?.text == "theirs\n")
        #expect(live.diskVersion(of: Self.note) == LiveFixture.v2)
        #expect(live.recoveryJournal(for: Self.note)?.recoveredText(from: "aone\n") == "abone\n")
    }

    /// The digest of a file can come back, but the save that was made for it can't.
    @Test
    func anEarlierVersionOnDiskDoesntReviveASave() throws {
        var (live, _) = try Self.edited()
        let request = try #require(live.saveRequest(for: Self.note))
        for (text, version) in [("two\n", LiveFixture.v2), ("one\n", LiveFixture.v1)] {
            #expect(try live.fileChanged(at: Self.note, text: text, version: version) == .conflict)
            _ = live.resolveConflict(in: Self.note, keepingEdits: true)
        }
        #expect(live.diskVersion(of: Self.note) == request.expectedVersion)
        #expect(live.didSave(request, version: LiveFixture.v2) == false)
        #expect(live.isDirty(Self.note) == true)
    }

    @Test
    func ofTwoSavesTheFirstToFinishCounts() throws {
        var (live, view) = try Self.edited()
        let first = try #require(live.saveRequest(for: Self.note))
        _ = try live.perform(.type("b"), in: view)
        let second = try #require(live.saveRequest(for: Self.note))
        _ = try live.perform(.type("c"), in: view)
        #expect(live.didSave(second, version: LiveFixture.v2) == true)
        #expect(live.didSave(first, version: DiskVersion("v3")) == false)
        #expect(live.diskVersion(of: Self.note) == LiveFixture.v2)
        // What was typed during the save is still unsaved, and can be recovered.
        #expect(live.isDirty(Self.note) == true)
        #expect(live.recoveryJournal(for: Self.note)?.recoveredText(from: "abone\n") == "abcone\n")
    }

    @Test(arguments: [true, false])
    func aSaveOfAnEarlierOpeningOrARemovedFileIsRejected(isReopened: Bool) throws {
        var (live, _) = try Self.edited()
        let request = try #require(live.saveRequest(for: Self.note))
        if isReopened == true {
            live.close(Self.note)
            #expect(live.didSave(request, version: LiveFixture.v2) == false)
            try live.open(Self.note, text: "one\n", version: LiveFixture.v1)
        }
        else {
            _ = try live.fileRemoved(at: Self.note)
        }
        #expect(live.didSave(request, version: LiveFixture.v2) == false)
        #expect(live.diskVersion(of: Self.note) == (isReopened == true ? LiveFixture.v1 : nil))
    }
}
