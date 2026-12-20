import IntertextCore
import Testing

@testable import IntertextNormalize

/// Segmented normalization.
struct SegmentNormalizationTests {

    @Test
    func laterDependencyEndsWin() {
        let early = SourceLocation(utf8Offset: 3, line: 1, column: 4)
        let late = SourceLocation(utf8Offset: 9, line: 2, column: 1)
        #expect(Normalizer.later(early, late) == late)
        #expect(Normalizer.later(late, early) == late)
        #expect(Normalizer.later(nil, late) == nil)
        #expect(Normalizer.later(late, nil) == nil)
    }

    @Test
    func attachedStateKeepsBlocksTogether() {
        let markdown = Normalizer().segments(markdown: "<!-- id: a -->\nPara.\n\nNext.\n")
        #expect(markdown.map(\.result.document.blocks.count) == [1, 1])
        let org = Normalizer().segments(org: ":PROPERTIES:\n:ID: d\n:END:\n#+TITLE: t\n\n#+NAME: n\nPara.\n* Head\n")
        #expect(org.map(\.isHeader) == [true, true, false, false])
        #expect(org.map(\.result.document.blocks.count) == [0, 0, 1, 1])
        #expect(org.map(\.hasContent) == [true, true, true, true])
        guard case .paragraph(let paragraph)? = org[2].result.document.blocks.first else {
            Issue.record("expected the named paragraph")
            return
        }
        #expect(paragraph.name == "n")
        let trailing = Normalizer().segments(markdown: "\nPara.\n<!-- id: x -->")
        #expect(trailing.map(\.carriesState) == [false, false, true])
        #expect(trailing.map(\.hasContent) == [false, true, true])
    }
}
