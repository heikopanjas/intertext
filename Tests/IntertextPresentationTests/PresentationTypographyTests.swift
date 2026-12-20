import IntertextCore
import IntertextStyle
import Testing

@testable import IntertextPresentation

/// Presentation runs and blocks carry the new typography properties to frontends.
struct PresentationTypographyTests {
    @Test func runsAndBlocksCarryFiguresLigaturesAlignmentAndHyphenation() {
        let theme = Theme(rules: [
            StyleRule(
                selector: .document, textStyle: TextStyleOverrides(fontFamily: "System Serif", numberStyle: .oldStyle),
                blockStyle: BlockStyleOverrides()),
            StyleRule(selector: .paragraph, blockStyle: BlockStyleOverrides(alignment: .justified, hyphenation: true)),
            StyleRule(selector: .codeBlock, textStyle: TextStyleOverrides(fontFamily: "System Mono", numberStyle: .lining, ligatures: false))
        ])
        let snapshot = PresentationFixture.snapshot("Text 2026\n\n```\nlet fi = 1\n```\n", analyzer: DocumentAnalyzer(theme: theme))
        #expect(snapshot.blocks[0].blockStyle.alignment == .justified)
        #expect(snapshot.blocks[0].blockStyle.hyphenation == true)
        #expect(snapshot.blocks[0].runs[0].textStyle.numberStyle == .oldStyle)
        #expect(snapshot.blocks[0].runs[0].textStyle.ligatures == true)
        #expect(snapshot.blocks[1].blockStyle.hyphenation == false)
        #expect(snapshot.blocks[1].runs[0].textStyle.fontFamily == "System Mono")
        #expect(snapshot.blocks[1].runs[0].textStyle.ligatures == false)
    }
}
