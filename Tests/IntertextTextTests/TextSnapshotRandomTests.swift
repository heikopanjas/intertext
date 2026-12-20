import IntertextCore
import Testing

@testable import IntertextText

/// Randomized edits on small chunks, checked after every step against a `String` oracle.
struct TextSnapshotRandomTests {

    private static let pieces = ["a", "bc", " ", "\t", "\n", "\r", "\r\n", "é", "e\u{301}", "👍🏽", "日本", "long text without breaks "]

    private func randomText(_ generator: inout SplitMix64) -> String {
        let count = Int(generator.next() % 4)
        return (0 ..< count).map { _ in return Self.pieces[Int(generator.next() % UInt64(Self.pieces.count))] }.joined()
    }

    /// Compares every query with the oracle, at every offset of the text.
    private func verify(_ snapshot: TextSnapshot, _ oracle: TextOracle) {
        #expect(snapshot.string == oracle.text)
        #expect(snapshot.utf8Count == oracle.bytes.count)
        #expect(snapshot.utf16Count == oracle.text.utf16.count)
        #expect(snapshot.lineCount == oracle.lineStarts.count)
        #expect(TreeValidation.isValid(snapshot) == true)
        for index in oracle.lineStarts.indices {
            #expect(snapshot.line(at: index) == oracle.line(index))
        }
        for offset in 0 ... oracle.bytes.count {
            #expect(snapshot.lineIndex(at: offset) == oracle.lineIndex(at: offset))
            #expect(snapshot.location(at: offset) == oracle.locations[offset])
            guard oracle.isScalarBoundary(offset) == true, oracle.isInsideCRLF(offset) == false else {
                #expect(snapshot.position(at: offset) == nil)
                continue
            }
            let position = oracle.utf16Position(at: offset)
            #expect(snapshot.position(at: offset) == position)
            #expect(snapshot.offset(of: position) == offset)
            let utf8 = TextPosition(line: position.line, character: offset - oracle.lineStarts[position.line])
            #expect(snapshot.position(at: offset, encoding: .utf8) == utf8)
            #expect(snapshot.offset(of: utf8, encoding: .utf8) == offset)
        }
    }

    @Test(arguments: [1, 2, 3, 4, 5, 6, 7, 8] as [UInt64])
    func randomEditsMatchAStringOracle(seed: UInt64) throws {
        var generator = SplitMix64(seed: seed)
        var oracle = TextOracle("")
        var snapshot = TextSnapshot("", chunkLimit: 8)
        var kept: [(TextSnapshot, String)] = []
        for step in 0 ..< 250 {
            let lower = Int(generator.next() % UInt64(oracle.bytes.count + 1))
            let upper = min(oracle.bytes.count, lower + Int(generator.next() % 16))
            let replacement = self.randomText(&generator)
            let edited = snapshot.replacing(lower ..< upper, with: replacement)
            if oracle.isScalarBoundary(lower) == true, oracle.isScalarBoundary(upper) == true {
                snapshot = try #require(edited)
                oracle = TextOracle(String(decoding: oracle.bytes[..<lower] + Array(replacement.utf8) + oracle.bytes[upper...], as: UTF8.self))
            }
            else {
                #expect(edited == nil)
            }
            self.verify(snapshot, oracle)
            if step % 25 == 0 {
                kept.append((snapshot, oracle.text))
            }
        }
        for (old, text) in kept {
            #expect(old.string == text)
            #expect(TreeValidation.isValid(old) == true)
        }
    }

    @Test
    func largeTextsStayBalancedUnderEditsAtBothEnds() throws {
        var generator = SplitMix64(seed: 99)
        var text = String(repeating: "line é\r\n", count: 400)
        var snapshot = TextSnapshot(text, chunkLimit: 8)
        for step in 0 ..< 200 {
            let replacement = self.randomText(&generator)
            let lower = step.isMultiple(of: 2) == true ? 0 : snapshot.utf8Count
            snapshot = try #require(snapshot.replacing(lower ..< lower, with: replacement))
            text = step.isMultiple(of: 2) == true ? replacement + text : text + replacement
        }
        let middle = try #require(snapshot.line(at: snapshot.lineCount / 2)).range.lowerBound
        snapshot = try #require(snapshot.replacing(middle ..< (middle + 1000), with: ""))
        #expect(TreeValidation.isValid(snapshot) == true)
        self.verify(snapshot, TextOracle(String(decoding: Array(text.utf8)[..<middle] + Array(text.utf8)[(middle + 1000)...], as: UTF8.self)))
    }
}
