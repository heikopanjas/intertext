import Foundation
import IntertextCore
import IntertextText
import Testing

@testable import IntertextHost

/// Recovery journals survive a restart; minimal differences stay on scalar boundaries.
struct RecoveryTests {

    private static let note = LiveFixture.url("note.md")
    private static let base = "# Note\r\nbody\r\n"

    @Test
    func unsavedEditsSurviveARestart() throws {
        var live = LiveFixture.live()
        try live.open(Self.note, text: Self.base, version: LiveFixture.v1)
        let view = try live.openView(on: Self.note)
        _ = try live.perform(.move(.documentEnd, extending: false), in: view)
        _ = try live.perform(.type("more é"), in: view)
        _ = try live.perform(.insertLineBreak, in: view)
        _ = try live.perform(.deleteBackward, in: view)
        let expected = try #require(live.session.documents[Self.note]?.text.string)
        let journal = try #require(live.recoveryJournal(for: Self.note))
        #expect(journal.entries.count == 3)
        #expect(journal.baseText == nil)

        let decoded = try JSONDecoder().decode(RecoveryJournal.self, from: JSONEncoder().encode(journal))
        #expect(decoded == journal)
        var restarted = LiveFixture.live()
        let changes = try restarted.open(Self.note, text: Self.base, version: LiveFixture.v1, recovering: decoded)
        #expect(changes.count == 1)
        #expect(restarted.session.documents[Self.note]?.text.string == expected)
        #expect(restarted.isDirty(Self.note) == true)
        #expect(restarted.recoveryJournal(for: Self.note)?.recoveredText(from: Self.base) == expected)
        #expect(restarted.pendingIndexUpdates == [Self.note])
    }

    @Test
    func aChangedBaseIsRefused() throws {
        let journal = RecoveryJournal(
            document: Self.note, base: Self.base, entries: [RecoveryEntry(revision: SourceRevision(1), replacements: [TextReplacement(range: 0 ..< 0, text: "x")])])
        var live = LiveFixture.live()
        #expect(throws: HostError.recoveryFailed(Self.note)) {
            try live.open(Self.note, text: "# Other\n", version: LiveFixture.v1, recovering: journal)
        }
        #expect(live.session.documents.isEmpty == true)
        #expect(journal.recoveredText(from: Self.base) == "x" + Self.base)
        let broken = RecoveryJournal(
            document: Self.note, base: Self.base, entries: [RecoveryEntry(revision: SourceRevision(1), replacements: [TextReplacement(range: 90 ..< 91, text: "")])])
        #expect(broken.recoveredText(from: Self.base) == nil)
        let empty = RecoveryJournal(document: Self.note, base: Self.base)
        #expect(try live.open(Self.note, text: Self.base, version: nil, recovering: empty).isEmpty == true)
    }

    /// Two files can start from the same text, such as an empty one.
    @Test(arguments: ["DEF", ""], [true, false])
    func aJournalOfAnotherFileIsRefused(base: String, isEmbedded: Bool) throws {
        let journal = RecoveryJournal(
            document: LiveFixture.url("other.md"), base: base, embeddingBase: isEmbedded,
            entries: [RecoveryEntry(revision: SourceRevision(1), replacements: [TextReplacement(range: 0 ..< base.utf8.count, text: "other")])])
        var live = LiveFixture.live()
        #expect(throws: HostError.recoveryFailed(Self.note)) {
            try live.open(Self.note, text: base, version: LiveFixture.v1, recovering: journal)
        }
        #expect(live.session.documents.isEmpty == true)
        #expect(live.workspace.files.isEmpty == true)
        // The same file under another spelling of its path is the same file.
        let dotted = URL(fileURLWithPath: "/ws/notes/sub/../other.md")
        #expect(try live.open(dotted, text: base, version: LiveFixture.v1, recovering: journal).count == 1)
        #expect(live.session.documents[LiveFixture.url("other.md")]?.text.string == "other")
    }

    @Test
    func newFilesEmbedTheirBase() throws {
        var live = LiveFixture.live()
        try live.open(Self.note, text: "draft", version: nil)
        #expect(live.isDirty(Self.note) == true)
        let journal = try #require(live.recoveryJournal(for: Self.note))
        #expect(journal.baseText == "draft")
        #expect(journal.baseDigest == RecoveryJournal.digest(of: "draft"))
        #expect(RecoveryJournal.digest(of: "") == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
    }

    @Test(arguments: [
        ("same", "same", 4 ..< 4, ""),
        ("one\ntwo\nthree\n", "one\n2\nthree\n", 4 ..< 7, "2"),
        ("é", "è", 0 ..< 2, "è"),
        ("é", "ש", 0 ..< 2, "ש"),
        ("abc", "abXbc", 2 ..< 2, "Xb"),
        ("", "new", 0 ..< 0, "new"),
        ("gone", "", 0 ..< 4, "")
    ])
    func differencesCoverOnlyTheChangedScalars(old: String, new: String, range: Range<Int>, text: String) throws {
        let replacement = TextReplacement.difference(from: old, to: new)
        #expect(replacement == TextReplacement(range: range, text: text))
        #expect(try TextSnapshot(old).replacing([replacement]).string == new)
    }
}
