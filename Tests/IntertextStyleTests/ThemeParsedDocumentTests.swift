import IntertextCore
import IntertextMarkdown
import IntertextNormalize
import IntertextOrg
import Testing

@testable import IntertextStyle

/// Every selector with a corresponding document node is reachable from real org and
/// Markdown input. `.orgTodoKeyword` and `.orgPropertyDrawer` have no node yet, so they are
/// not exercised here.
struct ThemeParsedDocumentTests {

    /// Each selector gets a distinct font size, so a resolved size names the rule that applied.
    private let theme = Theme(rules: [
        StyleRule(selector: .document, textStyle: TextStyleOverrides(fontSize: 1)),
        StyleRule(selector: .heading(level: 1), textStyle: TextStyleOverrides(fontSize: 2)),
        StyleRule(selector: .paragraph, textStyle: TextStyleOverrides(fontSize: 3)),
        StyleRule(selector: .list(depth: 1), textStyle: TextStyleOverrides(fontSize: 4)),
        StyleRule(selector: .codeBlock, textStyle: TextStyleOverrides(fontSize: 5)),
        StyleRule(selector: .emphasis, textStyle: TextStyleOverrides(fontSize: 6)),
        StyleRule(selector: .strong, textStyle: TextStyleOverrides(fontSize: 7)),
        StyleRule(selector: .inlineCode, textStyle: TextStyleOverrides(fontSize: 8)),
        StyleRule(selector: .underline, textStyle: TextStyleOverrides(fontSize: 9)),
        StyleRule(selector: .strikethrough, textStyle: TextStyleOverrides(fontSize: 10))
    ])

    private func sizes(of inlines: [StyledInline]) -> [Double] {
        return inlines.map(\.textStyle.fontSize)
    }

    @Test
    func markdownReachesEverySelectorItCanExpress() throws {
        let source = "# Title\n\n*em* **strong** `code`\n\n- item\n\n```swift\nlet x = 1\n```\n"
        let document = Normalizer().normalize(markdown: try MarkdownParser().parse(source)).document
        let styled = self.theme.resolve(document)

        #expect(styled.textStyle.fontSize == 1)
        #expect(styled.blocks.map(\.textStyle.fontSize) == [2, 3, 4, 5])
        #expect(self.sizes(of: styled.blocks[1].inlines) == [6, 3, 7, 3, 8])
        #expect(styled.blocks[2].children.first?.children.first?.textStyle.fontSize == 3)
    }

    @Test
    func orgReachesUnderlineAndStrikethrough() throws {
        let source = "* Title\n\n_under_ +strike+\n"
        let document = Normalizer().normalize(org: try OrgParser().parse(source)).document
        let styled = self.theme.resolve(document)

        #expect(styled.blocks.map(\.textStyle.fontSize) == [2, 3])
        #expect(self.sizes(of: styled.blocks[1].inlines) == [9, 3, 10])
    }
}
