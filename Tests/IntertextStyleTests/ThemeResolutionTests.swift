import IntertextCore
import Testing

@testable import IntertextStyle

/// Cascade semantics of `Theme.resolve(_:)`, on hand-built documents.
struct ThemeResolutionTests {

    private let body = TextStyle(fontFamily: "Iowan", fontSize: 15)

    private var bodyRule: StyleRule {
        return StyleRule(selector: .document, textStyle: TextStyleOverrides(fontFamily: "Iowan", fontSize: 15))
    }

    private func paragraph(_ inlines: [Inline]) -> Block {
        return .paragraph(Paragraph(inlines: inlines))
    }

    @Test
    func designWorkedExampleStrongInsideHeading() throws {
        let theme = Theme(rules: [
            self.bodyRule,
            StyleRule(selector: .heading(level: 1), textStyle: TextStyleOverrides(fontSize: 28, fontWeight: .bold)),
            StyleRule(selector: .strong, textStyle: TextStyleOverrides(fontWeight: .heavy))
        ])
        let document = Document(blocks: [.heading(Heading(level: 1, title: [.text("Title "), .strong([.text("now")])]))])

        let heading = try #require(theme.resolve(document).blocks.first)
        #expect(heading.textStyle == TextStyle(fontFamily: "Iowan", fontSize: 28, fontWeight: .bold))
        #expect(heading.inlines[0].textStyle == heading.textStyle)
        let strong = heading.inlines[1]
        #expect(strong.textStyle == TextStyle(fontFamily: "Iowan", fontSize: 28, fontWeight: .heavy))
        #expect(strong.children == [StyledInline(textStyle: strong.textStyle)])
    }

    @Test
    func withoutRulesEverythingUsesTheBuiltInDefaults() {
        let document = Document(blocks: [self.paragraph([.emphasis([.text("x")])])])
        let styled = Theme().resolve(document)
        #expect(styled.textStyle == TextStyle.builtInDefault)
        #expect(styled.blockStyle == BlockStyle())
        #expect(
            styled.blocks == [
                StyledBlock(
                    textStyle: .builtInDefault, blockStyle: BlockStyle(), inlines: [StyledInline(textStyle: .builtInDefault, children: [StyledInline(textStyle: .builtInDefault)])])
            ])
    }

    @Test
    func laterRuleWithTheSameSelectorWinsPerProperty() throws {
        let theme = Theme(rules: [
            StyleRule(selector: .paragraph, textStyle: TextStyleOverrides(fontFamily: "Iowan", fontSize: 15)),
            StyleRule(selector: .paragraph, textStyle: TextStyleOverrides(fontSize: 17))
        ])
        let paragraph = try #require(theme.resolve(Document(blocks: [self.paragraph([])])).blocks.first)
        #expect(paragraph.textStyle == TextStyle(fontFamily: "Iowan", fontSize: 17))
    }

    @Test
    func themeKeepsRulesInDeclarationOrder() {
        let rules = [StyleRule(selector: .paragraph), StyleRule(selector: .document), StyleRule(selector: .paragraph)]
        #expect(Theme(rules: rules).rules == rules)
        #expect(Theme(rules: rules) == Theme(rules: rules))
    }

    @Test
    func documentRuleSetsTheDocumentBlockStyle() {
        let theme = Theme(rules: [StyleRule(selector: .document, blockStyle: BlockStyleOverrides(indent: 4))])
        #expect(theme.resolve(Document()).blockStyle == BlockStyle(indent: 4))
    }

    @Test
    func blockPropertiesDoNotInherit() throws {
        let theme = Theme(rules: [
            StyleRule(selector: .quote, textStyle: TextStyleOverrides(fontWeight: .light), blockStyle: BlockStyleOverrides(indent: 12)),
            StyleRule(selector: .paragraph, blockStyle: BlockStyleOverrides(marginAfter: 6))
        ])
        let quote = try #require(theme.resolve(Document(blocks: [.quote([self.paragraph([])])])).blocks.first)
        #expect(quote.blockStyle == BlockStyle(indent: 12))
        let inner = try #require(quote.children.first)
        #expect(inner.blockStyle == BlockStyle(marginAfter: 6))
        #expect(inner.textStyle.fontWeight == .light)
    }

    @Test
    func listsCountDepthFromOneAndItemsInheritTheListTextStyle() throws {
        let theme = Theme(rules: [
            StyleRule(selector: .list(depth: 1), textStyle: TextStyleOverrides(fontSize: 14), blockStyle: BlockStyleOverrides(indent: 10)),
            StyleRule(selector: .list(depth: 2), textStyle: TextStyleOverrides(fontSize: 12))
        ])
        let nested = Block.list(ListBlock(kind: .unordered, items: [ListItem(blocks: [self.paragraph([])])]))
        let outer = Block.list(ListBlock(kind: .ordered(start: 1), items: [ListItem(blocks: [self.paragraph([]), nested])]))

        let list = try #require(theme.resolve(Document(blocks: [outer])).blocks.first)
        #expect(list.textStyle.fontSize == 14)
        #expect(list.blockStyle == BlockStyle(indent: 10))
        let item = try #require(list.children.first)
        #expect(item.textStyle.fontSize == 14)
        #expect(item.blockStyle == BlockStyle())
        #expect(item.children.count == 2)
        let inner = item.children[1]
        #expect(inner.textStyle.fontSize == 12)
        #expect(inner.children.first?.children.first?.textStyle.fontSize == 12)
    }

    @Test
    func codeBlocksUseTheirRule() throws {
        let theme = Theme(rules: [StyleRule(selector: .codeBlock, textStyle: TextStyleOverrides(fontFamily: "Menlo"), blockStyle: BlockStyleOverrides(marginBefore: 8))])
        let code = try #require(theme.resolve(Document(blocks: [.codeBlock(CodeBlock(text: "let x = 1"))])).blocks.first)
        #expect(code == StyledBlock(textStyle: TextStyle(fontFamily: "Menlo", fontSize: 16), blockStyle: BlockStyle(marginBefore: 8)))
    }

    @Test(arguments: [
        Block.table(Table(rows: [])),
        Block.thematicBreak(nil),
        Block.raw(RawBlock(format: .markdown, text: "<div>"))
    ])
    func blocksWithoutASelectorInheritTextAndUseDefaultLayout(block: Block) {
        let theme = Theme(rules: [self.bodyRule])
        #expect(theme.resolve(Document(blocks: [block])).blocks == [StyledBlock(textStyle: self.body, blockStyle: BlockStyle())])
    }

    @Test
    func cellsInheritTheTablesRule() throws {
        let theme = Theme(rules: [
            StyleRule(selector: .table, textStyle: TextStyleOverrides(fontSize: 11), blockStyle: BlockStyleOverrides(marginBefore: 8)),
            StyleRule(selector: .strong, textStyle: TextStyleOverrides(fontWeight: .bold))
        ])
        let rows = [TableRow(.rule), TableRow(.cells([TableCell(inlines: []), TableCell(inlines: [.strong([.text("x")])])]))]
        let table = try #require(theme.resolve(Document(blocks: [.table(Table(rows: rows))])).blocks.first)
        var plain = TextStyle.builtInDefault
        plain.fontSize = 11
        var bold = plain
        bold.fontWeight = .bold
        let cells = [
            StyledBlock(textStyle: plain, blockStyle: BlockStyle()),
            StyledBlock(textStyle: plain, blockStyle: BlockStyle(), inlines: [StyledInline(textStyle: bold, children: [StyledInline(textStyle: bold)])])
        ]
        #expect(table.textStyle == plain)
        #expect(table.blockStyle == BlockStyle(marginBefore: 8))
        #expect(table.children == [StyledBlock(textStyle: plain, blockStyle: BlockStyle()), StyledBlock(textStyle: plain, blockStyle: BlockStyle(), children: cells)])
    }

    @Test(arguments: [
        (Inline.emphasis([.text("x")]), StyleSelector.emphasis),
        (Inline.strong([.text("x")]), StyleSelector.strong),
        (Inline.underline([.text("x")]), StyleSelector.underline),
        (Inline.strikethrough([.text("x")]), StyleSelector.strikethrough)
    ])
    func spanInlinesApplyTheirRuleToThemselvesAndTheirChildren(inline: Inline, selector: StyleSelector) throws {
        let theme = Theme(rules: [self.bodyRule, StyleRule(selector: selector, textStyle: TextStyleOverrides(tracking: 1))])
        let span = try #require(theme.resolve(Document(blocks: [self.paragraph([inline])])).blocks.first?.inlines.first)
        let expected = TextStyle(fontFamily: "Iowan", fontSize: 15, tracking: 1)
        #expect(span == StyledInline(textStyle: expected, children: [StyledInline(textStyle: expected)]))
    }

    @Test
    func inlineCodeUsesItsRuleAndInlineCodeRulesAreOptional() throws {
        let code = Inline.code("x")
        let styled = try #require(
            Theme(rules: [StyleRule(selector: .inlineCode, textStyle: TextStyleOverrides(fontFamily: "Menlo"))]).resolve(Document(blocks: [self.paragraph([code])])).blocks.first)
        #expect(styled.inlines == [StyledInline(textStyle: TextStyle(fontFamily: "Menlo", fontSize: 16))])
        let unstyled = try #require(Theme().resolve(Document(blocks: [self.paragraph([code])])).blocks.first)
        #expect(unstyled.inlines == [StyledInline(textStyle: .builtInDefault)])
    }

    @Test
    func linksAndImagesMirrorTheirLabelAndAltText() throws {
        let theme = Theme(rules: [self.bodyRule, StyleRule(selector: .emphasis, textStyle: TextStyleOverrides(fontWeight: .light))])
        let link = Inline.link(Link(rawDestination: "a.md", label: [.emphasis([.text("label")])]))
        let image = Inline.image(Image(rawSource: "a.png", altText: [.text("alt")]))
        let inlines = try #require(theme.resolve(Document(blocks: [self.paragraph([link, image])])).blocks.first?.inlines)

        let light = TextStyle(fontFamily: "Iowan", fontSize: 15, fontWeight: .light)
        #expect(inlines[0] == StyledInline(textStyle: self.body, children: [StyledInline(textStyle: light, children: [StyledInline(textStyle: light)])]))
        #expect(inlines[1] == StyledInline(textStyle: self.body, children: [StyledInline(textStyle: self.body)]))
    }

    @Test
    func lineBreaksAndRawInlinesInheritTheirParentStyle() throws {
        let inlines: [Inline] = [.lineBreak(nil), .raw(RawInline(format: .org, text: "@@html:x@@"))]
        let styled = try #require(Theme(rules: [self.bodyRule]).resolve(Document(blocks: [self.paragraph(inlines)])).blocks.first)
        #expect(styled.inlines == [StyledInline(textStyle: self.body), StyledInline(textStyle: self.body)])
    }

    @Test
    func twoThemesStyleTheSameDocumentDifferently() {
        let document = Document(blocks: [self.paragraph([.text("x")])])
        let serif = Theme(rules: [StyleRule(selector: .document, textStyle: TextStyleOverrides(fontFamily: "Iowan"))]).resolve(document)
        let sans = Theme(rules: [StyleRule(selector: .document, textStyle: TextStyleOverrides(fontFamily: "Avenir"))]).resolve(document)
        #expect(serif.blocks[0].textStyle.fontFamily == "Iowan")
        #expect(sans.blocks[0].textStyle.fontFamily == "Avenir")
    }
}
