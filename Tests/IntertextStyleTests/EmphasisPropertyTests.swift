import IntertextCore
import Testing

@testable import IntertextStyle

/// Italic, underline, and strikethrough: off by default, turned on by rules, inherited.
struct EmphasisPropertyTests {
    static let theme = Theme(rules: [
        StyleRule(selector: .emphasis, textStyle: TextStyleOverrides(italic: true)),
        StyleRule(selector: .underline, textStyle: TextStyleOverrides(underline: true)),
        StyleRule(selector: .strikethrough, textStyle: TextStyleOverrides(strikethrough: true))
    ])

    @Test func theyStartOffAndExistingStylesResolveAsBefore() {
        #expect(TextStyle.builtInDefault.italic == false)
        #expect(TextStyle.builtInDefault.underline == false)
        #expect(TextStyle.builtInDefault.strikethrough == false)
        #expect(TextStyleOverrides() == TextStyleOverrides(italic: nil, underline: nil, strikethrough: nil))
        let plain = Theme().resolve(Document(blocks: [.paragraph(Paragraph(inlines: [.emphasis([.text("x")])]))]))
        #expect(plain.blocks[0].inlines[0].textStyle == .builtInDefault)
    }

    @Test func rulesTurnThemOnAndNestedEmphasisInheritsThem() {
        let inline = Inline.emphasis([.text("a "), .strong([.underline([.text("b")])]), .strikethrough([.text("c")])])
        let styled = Self.theme.resolve(Document(blocks: [.paragraph(Paragraph(inlines: [.text("x "), inline]))]))
        let inlines = styled.blocks[0].inlines
        #expect(inlines[0].textStyle.italic == false)
        let emphasis = inlines[1]
        #expect(emphasis.textStyle.italic == true)
        #expect(emphasis.children[1].children[0].textStyle == TextStyle(fontFamily: "System", fontSize: 16, italic: true, underline: true))
        #expect(emphasis.children[2].textStyle == TextStyle(fontFamily: "System", fontSize: 16, italic: true, strikethrough: true))
    }

    @Test func laterRulesWinPerPropertyAndRulesCanTurnThemOff() {
        let earlier = TextStyleOverrides(italic: true, underline: true, strikethrough: true)
        #expect(earlier.merging(TextStyleOverrides(underline: false)) == TextStyleOverrides(italic: true, underline: false, strikethrough: true))
        #expect(earlier.merging(TextStyleOverrides()) == earlier)
        let base = TextStyle(fontFamily: "Iowan", fontSize: 15, italic: true)
        #expect(TextStyleOverrides(italic: false).applied(to: base) == TextStyle(fontFamily: "Iowan", fontSize: 15))
        #expect(earlier.applied(to: base) == TextStyle(fontFamily: "Iowan", fontSize: 15, italic: true, underline: true, strikethrough: true))
    }
}
