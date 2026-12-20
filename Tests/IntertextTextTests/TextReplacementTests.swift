import Foundation
import IntertextCore
import Testing

@testable import IntertextText

/// Ordering, validation, and inverses of multi-range replacements.
struct TextReplacementTests {

    private static func replacement(_ range: Range<Int>, _ text: String) -> TextReplacement {
        return TextReplacement(range: range, text: text)
    }

    @Test
    func orderingIsByPositionAndKeepsTheOrderOfInsertionsAtOneOffset() throws {
        let first = Self.replacement(5 ..< 5, "A")
        let second = Self.replacement(5 ..< 5, "B")
        let replace = Self.replacement(5 ..< 7, "C")
        let early = Self.replacement(0 ..< 1, "D")
        #expect(try TextReplacement.ordered([replace, second, early, first]) == [early, second, first, replace])
    }

    @Test
    func overlappingRangesAreRejected() {
        #expect(throws: TextEditError.overlappingReplacements(2 ..< 6, 4 ..< 4)) {
            try TextReplacement.ordered([Self.replacement(4 ..< 4, "x"), Self.replacement(2 ..< 6, "y")])
        }
    }

    @Test
    func sourceEditsUseTheirByteOffsets() {
        let edit = SourceEdit(range: SourceSpan(start: SourceLocation(utf8Offset: 2, line: 9, column: 9), end: SourceLocation(utf8Offset: 4, line: 9, column: 9)), replacement: "x")
        #expect(TextReplacement(edit) == Self.replacement(2 ..< 4, "x"))
        #expect(Self.replacement(1 ..< 1, "").isEmpty == true)
        #expect(Self.replacement(1 ..< 2, "").isEmpty == false)
        #expect(Self.replacement(1 ..< 1, "a").isEmpty == false)
    }

    @Test
    func allRangesReferToTheOriginalText() throws {
        let snapshot = TextSnapshot("hello world", chunkLimit: 8)
        let edited = try snapshot.replacing([Self.replacement(6 ..< 11, "there"), Self.replacement(0 ..< 5, "HELLO"), Self.replacement(5 ..< 5, ",")])
        #expect(edited.string == "HELLO, there")
        #expect(snapshot.string == "hello world")
    }

    @Test
    func invalidRangesAndOverlapsChangeNothing() {
        let snapshot = TextSnapshot("héllo")
        #expect(throws: TextEditError.invalidRange(2 ..< 3)) {
            try snapshot.replacing([Self.replacement(0 ..< 1, "x"), Self.replacement(2 ..< 3, "y")])
        }
        #expect(throws: TextEditError.invalidRange(5 ..< 9)) {
            try snapshot.replacing([Self.replacement(5 ..< 9, "y")])
        }
        #expect(throws: TextEditError.overlappingReplacements(0 ..< 2, 1 ..< 3)) {
            try snapshot.replacing([Self.replacement(0 ..< 2, "x"), Self.replacement(1 ..< 3, "y")])
        }
    }

    @Test
    func theInverseRestoresTheText() throws {
        let snapshot = TextSnapshot("one two three")
        let (edited, change) = try snapshot.change([Self.replacement(8 ..< 13, "3"), Self.replacement(0 ..< 3, "eins"), Self.replacement(4 ..< 4, "and ")])
        #expect(edited.string == "eins and two 3")
        #expect(change.inverse == [Self.replacement(0 ..< 4, "one"), Self.replacement(5 ..< 9, ""), Self.replacement(13 ..< 14, "three")])
        #expect(try edited.replacing(change.inverse).string == "one two three")
    }

    @Test(arguments: [UInt64(3), 17, 2026])
    func randomReplacementsMatchTheOracle(seed: UInt64) throws {
        var generator = SplitMix64(seed: seed)
        let pieces = ["a", "\n", "\r\n", "é", "👍🏽", "日本", "e\u{301}"]
        var text = String((0 ..< 40).map { _ in return pieces[Int(generator.next() % UInt64(pieces.count))] }.joined())
        var snapshot = TextSnapshot(text, chunkLimit: 8)
        for _ in 0 ..< 60 {
            let boundaries = [0] + text.unicodeScalars.reduce(into: [Int]()) { $0.append(($0.last ?? 0) + $1.utf8.count) }
            let picks = (0 ..< 6).map { _ in return boundaries[Int(generator.next() % UInt64(boundaries.count))] }.sorted()
            var replacements: [TextReplacement] = []
            for index in stride(from: 0, to: picks.count, by: 2) {
                replacements.append(Self.replacement(picks[index] ..< picks[index + 1], pieces[Int(generator.next() % UInt64(pieces.count))]))
            }
            let (edited, change) = try snapshot.change(replacements.reversed())
            var expected = Array(text.utf8)
            for replacement in change.replacements.reversed() {
                expected.replaceSubrange(replacement.range, with: Array(replacement.text.utf8))
            }
            #expect(edited.string == String(decoding: expected, as: UTF8.self))
            #expect(try edited.replacing(change.inverse).string == text)
            #expect(TreeValidation.isValid(edited) == true)
            text = edited.string
            snapshot = edited
        }
    }
}
