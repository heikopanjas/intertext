import IntertextCore
import Testing

@testable import IntertextText

/// Comparing parts of texts, whether they share their chunks or not.
struct TextComparisonTests {

    @Test
    func partsAreComparedByTheirBytes() {
        for limit in [8, 13, 2048] {
            let text = TextSnapshot("Ein \u{E9} und e\u{301}, dann noch einiges mehr davon.", chunkLimit: 8)
            let copy = TextSnapshot(text.string, chunkLimit: limit)
            let length = text.utf8Count
            #expect(text.isIdentical(in: 0 ..< length, to: copy, in: 0 ..< length) == true)
            #expect(text.isIdentical(in: 3 ..< length, to: copy, in: 3 ..< length) == true)
            #expect(text.isIdentical(in: 3 ..< 9, to: copy, in: 4 ..< 10) == false)
            #expect(text.isIdentical(in: 0 ..< 4, to: copy, in: 0 ..< 5) == false)
            #expect(text.isIdentical(in: 5 ..< 5, to: copy, in: 9 ..< 9) == true)
        }
        // Two spellings of a character are equal to Swift and other bytes.
        let composed = TextSnapshot("\u{E9}x")
        let decomposed = TextSnapshot("e\u{301}")
        #expect(composed.isIdentical(in: 0 ..< 3, to: decomposed, in: 0 ..< 3) == false)
        #expect(TextSnapshot().isIdentical(in: 0 ..< 0, to: TextSnapshot(), in: 0 ..< 0) == true)
    }

    /// Around any edit the texts agree, and a wrong place is noticed.
    @Test
    func editedTextsAgreeAroundTheEdit() throws {
        var random = SplitMix64(seed: 5)
        var text = TextSnapshot(String(repeating: "0123456789abcdef", count: 40), chunkLimit: 16)
        for _ in 0 ..< 300 {
            let start = Int(random.next() % UInt64(text.utf8Count))
            let end = min(text.utf8Count, start + Int(random.next() % 5))
            let next = try #require(text.replacing(start ..< end, with: "Neu"))
            #expect(text.isIdentical(in: 0 ..< start, to: next, in: 0 ..< start) == true)
            #expect(text.isIdentical(in: end ..< text.utf8Count, to: next, in: start + 3 ..< next.utf8Count) == true)
            let places = start ..< min(text.utf8Count, next.utf8Count)
            #expect(text.isIdentical(in: places, to: next, in: places) == text.string(in: places).utf8.elementsEqual(next.string(in: places).utf8))
            text = next
        }
    }
}
