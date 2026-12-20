import IntertextText
import Testing

@testable import IntertextEditor

/// Mapping selections through replacements made elsewhere.
struct SelectionTests {

    private static func replacement(_ range: Range<Int>, _ text: String) -> TextReplacement {
        return TextReplacement(range: range, text: text)
    }

    @Test
    func basics() {
        let selection = Selection(anchor: 5, head: 2)
        #expect(selection.range == 2 ..< 5)
        #expect(selection.isEmpty == false)
        #expect(selection.affinity == .before)
        #expect(Selection.caret(3, affinity: .after) == Selection(anchor: 3, head: 3, affinity: .after))
        #expect(Selection.caret(3).isEmpty == true)
    }

    @Test
    func caretsFollowTheirAffinityAtInsertions() {
        let insertion = [Self.replacement(4 ..< 4, "xy")]
        #expect(Selection.caret(4).mapped(through: insertion) == Selection.caret(4))
        #expect(Selection.caret(4, affinity: .after).mapped(through: insertion) == Selection.caret(6, affinity: .after))
        #expect(Selection.caret(3).mapped(through: insertion) == Selection.caret(3))
        #expect(Selection.caret(5).mapped(through: insertion) == Selection.caret(7))
    }

    @Test
    func caretsInsideReplacedTextCollapseToAnEnd() {
        let replacement = [Self.replacement(2 ..< 6, "z")]
        #expect(Selection.caret(4).mapped(through: replacement) == Selection.caret(2))
        #expect(Selection.caret(4, affinity: .after).mapped(through: replacement) == Selection.caret(3, affinity: .after))
        #expect(Selection.caret(2, affinity: .after).mapped(through: replacement) == Selection.caret(2, affinity: .after))
        #expect(Selection.caret(6).mapped(through: replacement) == Selection.caret(3))
        #expect(Selection.caret(4).mapped(through: [Self.replacement(2 ..< 6, "")]) == Selection.caret(2))
    }

    @Test
    func selectionsDontGrowAtTheirEdges() {
        let selection = Selection(anchor: 2, head: 5)
        #expect(selection.mapped(through: [Self.replacement(2 ..< 2, "ab")]) == Selection(anchor: 4, head: 7))
        #expect(selection.mapped(through: [Self.replacement(5 ..< 5, "ab")]) == Selection(anchor: 2, head: 5))
        let reversed = Selection(anchor: 5, head: 2, affinity: .after)
        #expect(reversed.mapped(through: [Self.replacement(0 ..< 1, "")]) == Selection(anchor: 4, head: 1, affinity: .after))
    }

    @Test
    func selectionsInsideReplacedTextCollapseToItsStart() {
        #expect(Selection(anchor: 3, head: 4).mapped(through: [Self.replacement(2 ..< 6, "xyz")]) == Selection.caret(2))
        #expect(Selection(anchor: 3, head: 8).mapped(through: [Self.replacement(2 ..< 6, "xyz")]) == Selection(anchor: 5, head: 7))
    }

    @Test
    func severalReplacementsMapFromTheEnd() {
        let replacements = [Self.replacement(0 ..< 2, "X"), Self.replacement(2 ..< 2, "I"), Self.replacement(2 ..< 4, "Y"), Self.replacement(6 ..< 6, "ZZ")]
        #expect(Selection.caret(3).mapped(through: replacements) == Selection.caret(2))
        #expect(Selection.caret(2).mapped(through: replacements) == Selection.caret(1))
        #expect(Selection.caret(2, affinity: .after).mapped(through: replacements) == Selection.caret(2, affinity: .after))
        #expect(Selection.caret(5).mapped(through: replacements) == Selection.caret(4))
        #expect(Selection.caret(7).mapped(through: replacements) == Selection.caret(8))
    }
}
