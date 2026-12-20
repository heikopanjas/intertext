import Testing

@testable import IntertextText

/// Grapheme-cluster boundaries for caret movement.
struct TextSnapshotCharacterTests {

    /// Every cluster boundary of `text`, from `String`'s own segmentation.
    private static func boundaries(_ text: String) -> [Int] {
        return text.reduce(into: [0]) { $0.append(($0.last ?? 0) + $1.utf8.count) }
    }

    /// Checks every offset of `text` against `String`'s segmentation.
    private func verify(_ text: String) {
        let snapshot = TextSnapshot(text, chunkLimit: 8)
        let boundaries = Self.boundaries(text)
        let count = text.utf8.count
        for offset in -1 ... count + 1 {
            #expect(snapshot.isCharacterBoundary(offset) == boundaries.contains(offset), "offset \(offset)")
        }
        for (index, boundary) in boundaries.enumerated() {
            let next: Int? = index + 1 < boundaries.count ? boundaries[index + 1] : nil
            let previous: Int? = index > 0 ? boundaries[index - 1] : nil
            #expect(snapshot.characterBoundary(after: boundary) == next, "after \(boundary)")
            #expect(snapshot.characterBoundary(before: boundary) == previous, "before \(boundary)")
        }
    }

    @Test(arguments: [
        "", "abc", "a\u{65}\u{301}b", "a\r\nb", "a\rb", "\r\u{301}x", "x\n\u{301}y", "🇩🇪🇫🇷🇮", "a👩‍💻b", "👍🏽👍🏽", "日本語", "e\u{301}\u{302}\u{303}"
    ])
    func boundariesMatchStringSegmentation(text: String) {
        self.verify(text)
    }

    @Test
    func clustersLongerThanTheWindowAreFound() {
        let long = "x" + String(repeating: "\u{301}", count: 40)
        self.verify(long + "y")
        self.verify(long)
        self.verify("ab" + long + long + "cd")
    }

    @Test
    func longRunsWithoutASCIIFallBackToTheLineStart() {
        let run = String(repeating: "é", count: 300)
        self.verify("ab\n" + run + "e\u{301}" + run)
        self.verify(run + "🇩🇪🇫🇷" + run)
    }

    @Test
    func offsetsInsideScalarsAndOutsideTheTextHaveNoBoundary() {
        let snapshot = TextSnapshot("éa")
        #expect(snapshot.characterBoundary(after: 1) == nil)
        #expect(snapshot.characterBoundary(before: 1) == nil)
        #expect(snapshot.characterBoundary(after: -1) == nil)
        #expect(snapshot.characterBoundary(after: 3) == nil)
        #expect(snapshot.characterBoundary(before: 0) == nil)
        #expect(snapshot.characterBoundary(before: 4) == nil)
    }

    @Test
    func offsetsInsideAClusterLeadToItsEnds() {
        // e, combining acute (2 bytes), b: offset 1 lies inside the first cluster.
        let snapshot = TextSnapshot("e\u{301}b")
        #expect(snapshot.characterBoundary(after: 1) == 3)
        #expect(snapshot.characterBoundary(before: 1) == 0)
        #expect(snapshot.characterBoundary(before: 3) == 0)
        let crlf = TextSnapshot("a\r\nb")
        #expect(crlf.characterBoundary(after: 2) == 3)
        #expect(crlf.characterBoundary(before: 2) == 1)
    }

    @Test(arguments: [UInt64(5), 99, 4242])
    func randomTextsMatchStringSegmentation(seed: UInt64) {
        var generator = SplitMix64(seed: seed)
        let pieces = ["a", " ", "\n", "\r", "\r\n", "é", "e", "\u{301}", "\u{200D}", "👩", "💻", "🇩", "🇪", "👍", "🏽", "日", "\u{1100}", "\u{1161}", "\u{11A8}"]
        for _ in 0 ..< 20 {
            let text = (0 ..< 30).map { _ in return pieces[Int(generator.next() % UInt64(pieces.count))] }.joined()
            self.verify(text)
        }
    }
}
