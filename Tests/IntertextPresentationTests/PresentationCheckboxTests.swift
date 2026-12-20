import IntertextCore
import Testing

@testable import IntertextPresentation

/// Checkboxes show as a list item container property; their bytes are hidden like markup.
struct PresentationCheckboxTests {
    @Test func checkboxReachesTheItemContainerAndLeavesTheText() {
        let snapshot = PresentationFixture.snapshot("- [x] Bread\n  more\n- Milk\n")
        #expect(
            snapshot.blocks.map(\.containers) == [
                [.listItem(kind: .unordered, index: 0, isFirstBlock: true, checkbox: .checked)],
                [.listItem(kind: .unordered, index: 1, isFirstBlock: true, checkbox: nil)]
            ])
        #expect(snapshot.blocks[0].text.hasPrefix("Bread") == true)
    }

    @Test func emptyTaskStillShowsItsCheckbox() {
        let snapshot = PresentationFixture.snapshot("- [ ]\n")
        #expect(snapshot.blocks.map(\.containers) == [[.listItem(kind: .unordered, index: 0, isFirstBlock: true, checkbox: .unchecked)]])
    }

    @Test func caretInsideTheCheckboxSnapsToTheText() {
        let snapshot = PresentationFixture.snapshot("- [ ] Milk\n")
        for offset in 2 ... 5 {
            #expect(snapshot.position(forSource: offset, affinity: .preceding) == PresentationPosition(block: 0, offset: 0))
            #expect(snapshot.position(forSource: offset, affinity: .following) == PresentationPosition(block: 0, offset: 0))
        }
        #expect(snapshot.sourceOffset(at: PresentationPosition(block: 0, offset: 0)) == 6)
        #expect(snapshot.position(forSource: 1) == nil)
    }

    @Test func caretInALeadingCookieSnapsToTheText() {
        let snapshot = PresentationFixture.snapshot("- [2/3] Groceries\n", format: .org)
        #expect(snapshot.position(forSource: 3, affinity: .following) == PresentationPosition(block: 0, offset: 0))
    }

    @Test func laterBlocksOfAnItemKeepTheirOwnSource() {
        let snapshot = PresentationFixture.snapshot("- [ ] Milk\n\n  second\n")
        #expect(snapshot.blocks[0].source?.lowerBound == 2)
        #expect(snapshot.blocks[1].source?.lowerBound == 12)
    }

    @Test func orgCookieIsHiddenFromTheHeadingAndItemText() {
        let snapshot = PresentationFixture.snapshot("* Groceries [1/2]\n- [-] Week [50%]\n", format: .org)
        #expect(snapshot.blocks.map(\.text) == ["Groceries", "Week"])
        #expect(snapshot.blocks[1].containers == [.listItem(kind: .unordered, index: 0, isFirstBlock: true, checkbox: .partial)])
    }
}
