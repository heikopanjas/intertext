import Foundation
import IntertextCore
import IntertextStyle
import IntertextText
import Testing

@testable import IntertextPresentation

/// Incremental updates equal a full analysis of the new text.
struct IncrementalAnalysisTests {

    private static let analyzer = DocumentAnalyzer(
        theme: Theme(rules: [StyleRule(selector: .strong, textStyle: TextStyleOverrides(fontWeight: .bold))]),
        transclusions: { _ in return [.paragraph(Paragraph(inlines: [.text("shown")]))] })

    private static let markdownPieces = [
        "# Heading *one*\n", "Some **strong** text\nwrapped here.\n", "\n", "\n\n", "- item\n- item two\n  - nested\n", "1. first\n2. second\n",
        "```swift\nlet a = 1\n\nlet b = 2\n```\n", "```\nnever closed\n", "<!-- id: p1 -->\n", "Para <!-- id: p2 -->\n", "> quote line\n",
        "[T](t.md) <!-- transclude -->\n", "  indented para\n", "crlf line\r\n", "é accents ü\n", "---\n", "    code-ish\n", "- [link](x.md#a)\n\n  more\n", "- [ ] task\n",
        "- [x] done\n  - [ ] sub\n"
    ]
    private static let orgPieces = [
        "* Heading /one/\n", "Some *strong* text\nwrapped here.\n", "\n", "\n\n", "- item\n- item two\n  - nested\n", "- [-] g [1/2]\n  - [X] a\n", "** h [50%] :t:\n", "#+NAME: named\n",
        "#+ATTR_INTERTEXT: :id f1\n",
        "#+BEGIN_SRC swift\nlet a = 1\n#+END_SRC\n", "#+BEGIN_SRC\nnever closed\n", ":PROPERTIES:\n:ID: x\n:END:\n", "#+TITLE: Title\n", "** TODO Task :tag:\n",
        "SCHEDULED: <2026-12-03>\n", "#+TRANSCLUDE: [[file:t.org]]\n", "crlf line\r\n", "é accents ü\n", ":END:\n", "1. first\n", "| a | *b* |\n|---+---|\n| 1 |\n", "| c |\n",
        "- item\n  | in | item |\n  more\n"
    ]
    private static let insertions = [
        "x", "|", "| ", "|-", "[ ] ", "[X]", "[1/2]", "\n", "\n\n", "# ", "* ", "- ", "```", "#+END_SRC\n", ":END:\n", "<!-- id: z -->", "**", "  ", "é", "\r\n", "---\n", ""
    ]

    private func document(_ text: String, format: SourceFormat, revision: Int = 0) -> SourceDocument {
        return PresentationFixture.document(text, format: format, revision: revision)
    }

    /// A random document of `count` pieces, then `edits` random changes, each checked.
    @discardableResult
    private func check(format: SourceFormat, seed: UInt64, pieces: [String], count: Int, edits: Int) throws -> Int {
        var incremental = 0
        var random = SeededRandom(seed: seed)
        var text = (0 ..< count).map { _ in return random.pick(pieces) }.joined()
        var document = self.document(text, format: format)
        var snapshot = Self.analyzer.analyze(document)
        var pending: [[TextReplacement]] = []
        for step in 0 ..< edits {
            let length = document.text.utf8Count
            var start = random.next(length + 1)
            while document.text.text(in: start ..< start) == nil {
                start -= 1
            }
            var end = min(length, start + random.next(12))
            while document.text.text(in: start ..< end) == nil {
                end -= 1
            }
            let replacement = TextReplacement(range: start ..< end, text: random.pick(Self.insertions + pieces))
            let change = try document.replace([replacement])
            pending.append(change.replacements)
            text = document.text.string
            // Some steps update after several changes at once.
            if step % 3 != 1 {
                let updated = Self.analyzer.update(snapshot, to: document, through: pending)
                let full = Self.analyzer.analyze(document)
                #expect(updated == full, "seed \(seed), step \(step), text \(text.debugDescription)")
                #expect(updated.blockCount == full.blockCount)
                if updated.derivation != nil {
                    incremental += 1
                }
                snapshot = updated
                pending = []
            }
        }
        return incremental
    }

    @Test
    func markdownUpdatesMatchFullAnalysis() throws {
        var incremental = 0
        for seed in 0 ..< 60 {
            incremental += try self.check(format: .markdown, seed: UInt64(seed), pieces: Self.markdownPieces, count: 24, edits: 12)
        }
        print("markdown incremental", incremental)
        #expect(incremental > 300)
    }

    @Test
    func orgUpdatesMatchFullAnalysis() throws {
        var incremental = 0
        for seed in 0 ..< 60 {
            incremental += try self.check(format: .org, seed: UInt64(seed), pieces: Self.orgPieces, count: 24, edits: 12)
        }
        print("org incremental", incremental)
        #expect(incremental > 200)
    }

    /// `count` paragraphs, each two lines long.
    private static func paragraphs(_ count: Int) -> String {
        return (0 ..< count).map { return "Paragraph \($0) with *emphasis*\nand a second line.\n\n" }.joined()
    }

    private func edited(_ text: String, format: SourceFormat = .markdown, _ replacement: TextReplacement) throws -> (PresentationSnapshot, SourceDocument, [[TextReplacement]]) {
        var document = self.document(text, format: format)
        let snapshot = Self.analyzer.analyze(document)
        let change = try document.replace([replacement])
        return (snapshot, document, [change.replacements])
    }

    @Test
    func aLocalEditReplacesOnlyItsBlocksAndMovesTheRest() throws {
        let text = Self.paragraphs(40)
        let (snapshot, document, changes) = try self.edited(text, TextReplacement(range: 150 ..< 150, text: "inserted "))
        let updated = Self.analyzer.update(snapshot, to: document, through: changes)
        #expect(updated.derivation == SnapshotDerivation(previousRevision: .initial, removedBlocks: 3 ..< 4, insertedBlocks: 3 ..< 4))
        // Blocks after the edit keep their stored positions and shift when read.
        #expect(updated.shift(of: 30).offset == 9)
        #expect(updated.block(at: 30) == Self.analyzer.analyze(document).block(at: 30))
        #expect(updated.position(forSource: (updated.block(at: 30)?.source?.lowerBound ?? 0) + 2) == PresentationPosition(block: 30, offset: 2))
        #expect(updated.block(at: 80) == nil)
        #expect(updated.block(at: -1) == nil)

        var tracker = PresentationTracker(document: PresentationFixture.uri)
        _ = tracker.offer(snapshot)
        let update = tracker.offer(updated)
        #expect(update?.removedBlocks == 3 ..< 4)
        #expect(update?.insertedBlocks == 3 ..< 4)
    }

    @Test
    func aChangeThatRunsToTheEndGrowsTheWindow() throws {
        let text = Self.paragraphs(30)
        let (snapshot, document, changes) = try self.edited(text, TextReplacement(range: 96 ..< 96, text: "```\n"))
        let updated = Self.analyzer.update(snapshot, to: document, through: changes)
        #expect(updated == Self.analyzer.analyze(document))
        #expect(updated.derivation?.insertedBlocks.upperBound == updated.blockCount)
    }

    @Test
    func updatesFallBackToFullAnalysisWhenTheyMust() throws {
        let text = Self.paragraphs(6)
        let (snapshot, document, changes) = try self.edited(text, TextReplacement(range: 60 ..< 61, text: "Y"))
        // A snapshot built from content, another document, a missing change, or text that
        // doesn't add up.
        let built = PresentationSnapshot(document: PresentationFixture.uri, revision: .initial, content: snapshot.content, origins: [])
        let other = SourceDocument(
            identity: SourceIdentity(uri: URL(fileURLWithPath: "/other.md"), format: .markdown), text: document.text, revision: document.revision)
        for (old, new, through) in [
            (built, document, changes), (snapshot, other, changes), (snapshot, document, []), (snapshot, document, [[TextReplacement(range: 0 ..< 0, text: "zz")]])
        ] {
            let updated = Self.analyzer.update(old, to: new, through: through)
            #expect(updated.derivation == nil)
            #expect(updated == Self.analyzer.analyze(new))
        }
        // Plain text, an edit in the first segment, and an edit to the header.
        let plain = try self.edited("a\n\nb\n", format: .text, TextReplacement(range: 0 ..< 0, text: "x"))
        #expect(Self.analyzer.update(plain.0, to: plain.1, through: plain.2).derivation == nil)
        let first = try self.edited(text, TextReplacement(range: 0 ..< 0, text: "x"))
        #expect(Self.analyzer.update(first.0, to: first.1, through: first.2).derivation == nil)
        let header = try self.edited("Para.\n\n#+TITLE: Old\n\nMore.\n", format: .org, TextReplacement(range: 16 ..< 19, text: "New"))
        let retitled = Self.analyzer.update(header.0, to: header.1, through: header.2)
        #expect(retitled.derivation == nil)
        #expect(retitled.content.metadata.fields["title"] == "New")
        let leading = try self.edited("\n\n:PROPERTIES:\n:ID: d\n:END:\nPara.\n", format: .org, TextReplacement(range: 30 ..< 30, text: "x"))
        #expect(Self.analyzer.update(leading.0, to: leading.1, through: leading.2) == Self.analyzer.analyze(leading.1))
    }

    @Test
    func unchangedTextKeepsTheSegments() throws {
        var document = self.document(Self.paragraphs(3), format: .markdown)
        let snapshot = Self.analyzer.analyze(document)
        // An empty replacement advances the revision without changing the text.
        let change = try document.replace([TextReplacement(range: 60 ..< 60, text: "")])
        let updated = Self.analyzer.update(snapshot, to: document, through: [change.replacements])
        #expect(updated.revision == SourceRevision(1))
        #expect(updated.derivation?.insertedBlocks == 0 ..< 0)
        #expect(updated.blocks == snapshot.blocks)
    }

    @Test
    func emptyDocumentsShowNothing() {
        let snapshot = Self.analyzer.analyze(self.document("", format: .markdown))
        #expect(snapshot.blockCount == 0)
        #expect(snapshot.position(forSource: 0) == nil)
        #expect(snapshot.content == Document())
    }

    @Test
    func theTrackerDiffsDerivedSnapshotsItDidntShow() throws {
        let text = Self.paragraphs(5)
        var document = self.document(text, format: .markdown)
        let first = Self.analyzer.analyze(document)
        let change = try document.replace([TextReplacement(range: 70 ..< 70, text: "x")])
        let second = Self.analyzer.update(first, to: document, through: [change.replacements])
        let next = try document.replace([TextReplacement(range: 70 ..< 71, text: "")])
        let third = Self.analyzer.update(second, to: document, through: [next.replacements])
        var tracker = PresentationTracker(document: PresentationFixture.uri)
        _ = tracker.offer(first)
        // Derived from the second snapshot, which the tracker never showed: it diffs instead.
        let update = tracker.offer(third)
        #expect(update?.removedBlocks == 5 ..< 5)
        #expect(update?.insertedBlocks == 5 ..< 5)
    }

    @Test
    func aSearchThatReadsToTheWindowsEndGrowsTheWindow() throws {
        // The heading looks for its drawer's :END: through every property line, here to the
        // end of the text; the lines then stand on their own, one segment each.
        let text = "Intro.\n\nPara.\nline two.\n\n* H\n:PROPERTIES:\n" + (0 ..< 12).map { return ":P\($0): v\n" }.joined()
        let (snapshot, document, changes) = try self.edited(text, format: .org, TextReplacement(range: 28 ..< 28, text: "eading"))
        let updated = Self.analyzer.update(snapshot, to: document, through: changes)
        #expect(updated == Self.analyzer.analyze(document))
        #expect(updated.derivation != nil)
    }

    @Test
    func backgroundAnalysesNeverReplaceNewerOnes() async throws {
        var document = self.document(Self.paragraphs(20), format: .markdown)
        var revisions = [document]
        for _ in 0 ..< 8 {
            _ = try document.replace([TextReplacement(range: 200 ..< 200, text: "x")])
            revisions.append(document)
        }
        let analyzer = Self.analyzer
        // Analyses run in parallel and finish in any order.
        let finished = await withTaskGroup(of: PresentationSnapshot.self) { group in
            for revision in revisions {
                group.addTask {
                    return analyzer.analyze(revision)
                }
            }
            var finished: [PresentationSnapshot] = []
            for await snapshot in group {
                finished.append(snapshot)
            }
            return finished
        }
        var tracker = PresentationTracker(document: PresentationFixture.uri)
        for snapshot in finished {
            _ = tracker.offer(snapshot)
        }
        #expect(tracker.presentation?.revision == document.revision)
        #expect(tracker.presentation == analyzer.analyze(document))
    }
}
