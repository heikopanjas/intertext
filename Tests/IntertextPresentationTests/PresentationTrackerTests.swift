import Foundation
import IntertextCore
import IntertextText
import Testing

@testable import IntertextPresentation

/// Analysis results arriving late and out of order.
struct PresentationTrackerTests {

    private static let text = "# A\n\none\n\ntwo\n\nthree\n"

    @Test
    func theFirstPresentationInsertsEveryBlock() throws {
        var tracker = PresentationTracker(document: PresentationFixture.uri)
        #expect(tracker.isCurrent == false)
        let offered = tracker.offer(PresentationFixture.snapshot(Self.text))
        let update = try #require(offered)
        #expect(update == PresentationUpdate(document: PresentationFixture.uri, previousRevision: nil, revision: .initial, removedBlocks: 0 ..< 0, insertedBlocks: 0 ..< 4))
        #expect(tracker.isCurrent == true)
    }

    @Test
    func updatesNameOnlyTheChangedBlocksEvenWhenLaterOnesMoved() throws {
        var tracker = PresentationTracker(document: PresentationFixture.uri)
        _ = tracker.offer(PresentationFixture.snapshot(Self.text))
        let edited = "# A\n\none more\n\ntwo\n\nthree\n"
        let offered = tracker.offer(PresentationFixture.snapshot(edited, revision: 1))
        let update = try #require(offered)
        #expect(update.removedBlocks == 1 ..< 2)
        #expect(update.insertedBlocks == 1 ..< 2)
        #expect(update.previousRevision == .initial)
        let offeredSplit = tracker.offer(PresentationFixture.snapshot("# A\n\none\n\nmore\n\ntwo\n\nthree\n", revision: 2))
        let split = try #require(offeredSplit)
        #expect(split.removedBlocks == 1 ..< 2)
        #expect(split.insertedBlocks == 1 ..< 3)
    }

    /// Swift compares both spellings as equal, but offsets inside the text lead to other places in the source.
    @Test
    func anotherSpellingChangesTheBlock() throws {
        var tracker = PresentationTracker(document: PresentationFixture.uri)
        _ = tracker.offer(PresentationFixture.snapshot("one\n\n\u{E9}a\u{301}\n\ntwo\n"))
        let offered = tracker.offer(PresentationFixture.snapshot("one\n\ne\u{301}\u{E1}\n\ntwo\n", revision: 1))
        let update = try #require(offered)
        #expect(update.removedBlocks == 1 ..< 2)
        #expect(update.insertedBlocks == 1 ..< 2)
    }

    @Test
    func generatedBlocksCompareByContent() throws {
        let analyzer = DocumentAnalyzer(transclusions: { _ in return [.paragraph(Paragraph(inlines: [.text("shown")]))] })
        var tracker = PresentationTracker(document: PresentationFixture.uri)
        _ = tracker.offer(PresentationFixture.snapshot("[T](t.md) <!-- transclude -->\n\nend\n", analyzer: analyzer))
        let offered = tracker.offer(PresentationFixture.snapshot("[T](t.md) <!-- transclude -->\n\nthe end\n", revision: 1, analyzer: analyzer))
        let update = try #require(offered)
        #expect(update.removedBlocks == 2 ..< 3)
        #expect(update.insertedBlocks == 2 ..< 3)
    }

    @Test
    func lateResultsNeverReplaceNewerOnes() throws {
        var tracker = PresentationTracker(document: PresentationFixture.uri)
        tracker.sourceChanged(to: SourceRevision(1))
        tracker.sourceChanged(to: SourceRevision(2))
        tracker.sourceChanged(to: SourceRevision(1))
        #expect(tracker.sourceRevision == SourceRevision(2))
        let current = tracker.offer(PresentationFixture.snapshot("b", revision: 2))
        let late = tracker.offer(PresentationFixture.snapshot("a", revision: 1))
        let repeated = tracker.offer(PresentationFixture.snapshot("b", revision: 2))
        #expect(current != nil)
        #expect(late == nil)
        #expect(repeated == nil)
        #expect(tracker.presentation?.blocks.first?.text == "b")
        tracker.sourceChanged(to: SourceRevision(3))
        #expect(tracker.isCurrent == false)
        let other = SourceDocument(
            identity: SourceIdentity(uri: URL(fileURLWithPath: "/notes/b.md"), format: .markdown, language: nil), text: TextSnapshot("c"), revision: SourceRevision(9))
        let foreign = tracker.offer(DocumentAnalyzer().analyze(other))
        #expect(foreign == nil)
    }

    @Test
    func analysisOfAnyFormatIsTaggedWithItsRevision() {
        let snapshot = PresentationFixture.snapshot("let a = 1\r\nb", format: .unknown("swift"), revision: 4)
        #expect(snapshot.revision == SourceRevision(4))
        #expect(snapshot.document == PresentationFixture.uri)
        #expect(snapshot.blocks.map(\.kind) == [.raw])
        #expect(snapshot.blocks.first?.text == "let a = 1\r\nb")
        #expect(snapshot.position(forSource: 12) == PresentationPosition(block: 0, offset: 12))
        let org = PresentationFixture.snapshot("#+BEGIN_SRC\nx\n", format: .org)
        #expect(org.diagnostics.map(\.severity) == [.warning])
    }
}
