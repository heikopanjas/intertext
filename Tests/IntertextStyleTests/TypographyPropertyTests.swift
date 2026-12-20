import IntertextCore
import Testing

@testable import IntertextStyle

/// Figures, ligatures, alignment, and hyphenation: text properties inherit, block properties don't.
struct TypographyPropertyTests {
    static let paragraph = Block.paragraph(Paragraph(inlines: [.text("Text 2026")]))
    static let code = Block.codeBlock(CodeBlock(language: "swift", text: "let fi = 1"))

    @Test func newPropertiesStartFromTheirDefaults() {
        #expect(TextStyle.builtInDefault.numberStyle == .lining)
        #expect(TextStyle.builtInDefault.ligatures == true)
        #expect(BlockStyle().alignment == .natural)
        #expect(BlockStyle().hyphenation == false)
        #expect(TextStyleOverrides() == TextStyleOverrides(numberStyle: nil, ligatures: nil))
        #expect(BlockStyleOverrides() == BlockStyleOverrides(alignment: nil, hyphenation: nil))
    }

    @Test func codeBlockRuleWinsOverTheDocumentRule() {
        let theme = Theme(rules: [
            StyleRule(selector: .document, textStyle: TextStyleOverrides(numberStyle: .oldStyle, ligatures: true)),
            StyleRule(selector: .codeBlock, textStyle: TextStyleOverrides(numberStyle: .lining, ligatures: false))
        ])
        let styled = theme.resolve(Document(blocks: [Self.paragraph, Self.code]))
        #expect(styled.textStyle.ligatures == true)
        #expect(styled.blocks[0].textStyle.numberStyle == .oldStyle)
        #expect(styled.blocks[0].textStyle.ligatures == true)
        #expect(styled.blocks[1].textStyle.numberStyle == .lining)
        #expect(styled.blocks[1].textStyle.ligatures == false)
    }

    @Test func blocksDontInheritTheListsAlignmentOrHyphenation() {
        let theme = Theme(rules: [
            StyleRule(selector: .list(depth: 1), blockStyle: BlockStyleOverrides(alignment: .justified, hyphenation: true)),
            StyleRule(selector: .paragraph, blockStyle: BlockStyleOverrides(hyphenation: true))
        ])
        let list = Block.list(ListBlock(kind: .unordered, items: [ListItem(blocks: [Self.paragraph])]))
        let styled = theme.resolve(Document(blocks: [list, Self.paragraph]))
        #expect(styled.blocks[0].blockStyle.alignment == .justified)
        let nested = styled.blocks[0].children[0].children[0].blockStyle
        #expect(nested.alignment == .natural)
        #expect(nested.hyphenation == true)
        #expect(styled.blocks[1].blockStyle == BlockStyle(hyphenation: true))
    }

    @Test func existingPropertiesResolveAsBefore() {
        let theme = Theme(rules: [
            StyleRule(selector: .document, textStyle: TextStyleOverrides(fontFamily: "Iowan", fontSize: 15, lineHeight: .multiple(1.3), tracking: 0.2)),
            StyleRule(selector: .paragraph, blockStyle: BlockStyleOverrides(marginAfter: 6, indent: 2))
        ])
        let styled = theme.resolve(Document(blocks: [Self.paragraph]))
        #expect(styled.blocks[0].textStyle == TextStyle(fontFamily: "Iowan", fontSize: 15, lineHeight: .multiple(1.3), tracking: 0.2))
        #expect(styled.blocks[0].blockStyle == BlockStyle(marginAfter: 6, indent: 2))
    }

    @Test func laterRulesForOneSelectorWinPerProperty() {
        let earlier = TextStyleOverrides(numberStyle: .oldStyle, ligatures: false)
        #expect(earlier.merging(TextStyleOverrides(ligatures: true)) == TextStyleOverrides(numberStyle: .oldStyle, ligatures: true))
        #expect(earlier.merging(TextStyleOverrides()) == earlier)
        let block = BlockStyleOverrides(alignment: .justified, hyphenation: true)
        #expect(block.merging(BlockStyleOverrides(hyphenation: false)) == BlockStyleOverrides(alignment: .justified, hyphenation: false))
        #expect(block.merging(BlockStyleOverrides()) == block)
        #expect(block.applied(to: BlockStyle()) == BlockStyle(alignment: .justified, hyphenation: true))
        #expect(earlier.applied(to: .builtInDefault) == TextStyle(fontFamily: "System", fontSize: 16, numberStyle: .oldStyle, ligatures: false))
    }
}
