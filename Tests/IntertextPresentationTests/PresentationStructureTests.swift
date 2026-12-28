import IntertextCore
import IntertextStyle
import Testing

@testable import IntertextPresentation

/// How documents flatten into blocks, runs, containers, and decorations.
struct PresentationStructureTests {

    private static let theme = Theme(rules: [
        StyleRule(selector: .heading(level: 1), textStyle: TextStyleOverrides(fontSize: 28)),
        StyleRule(selector: .strong, textStyle: TextStyleOverrides(fontWeight: .bold)),
        StyleRule(selector: .inlineCode, textStyle: TextStyleOverrides(fontFamily: "Mono"))
    ])

    @Test
    func headingsAndParagraphsBecomeStyledRuns() {
        let snapshot = PresentationFixture.snapshot("# Title **bold** `c`\n\n[a *b*](x.md)\n", analyzer: DocumentAnalyzer(theme: Self.theme))
        #expect(snapshot.blocks.map(\.kind) == [.heading(level: 1, todoKeyword: nil, tags: []), .paragraph])
        let heading = snapshot.blocks[0]
        #expect(heading.runs.map(\.text) == ["Title ", "bold", " ", "c"])
        #expect(heading.runs.map(\.textStyle.fontSize) == [28, 28, 28, 28])
        #expect(heading.runs[1].textStyle.fontWeight == .bold)
        #expect(heading.runs[3].decorations == [.code])
        #expect(heading.runs[3].textStyle.fontFamily == "Mono")
        #expect(heading.source == 0 ..< 20)
        let link = RunDecoration.link(destination: "x.md", address: .path("x.md", anchor: nil))
        #expect(snapshot.blocks[1].runs.map(\.decorations) == [[link], [link]])
    }

    @Test
    func orgHeadingsKeepTheirKeywordAndTags() {
        let snapshot = PresentationFixture.snapshot("* TODO Plan :a:b:\n", format: .org)
        #expect(snapshot.blocks.first?.kind == .heading(level: 1, todoKeyword: "TODO", tags: ["a", "b"]))
        #expect(snapshot.blocks.first?.text == "Plan")
    }

    @Test
    func listItemsCarryTheirContainers() {
        let snapshot = PresentationFixture.snapshot("- one\n- two\n  1. deep\n")
        #expect(snapshot.blocks.map(\.text) == ["one", "two", "deep"])
        #expect(
            snapshot.blocks.map(\.containers) == [
                [.listItem(kind: .unordered, index: 0, isFirstBlock: true, checkbox: nil)],
                [.listItem(kind: .unordered, index: 1, isFirstBlock: true, checkbox: nil)],
                [.listItem(kind: .unordered, index: 1, isFirstBlock: false, checkbox: nil), .listItem(kind: .ordered(start: 1), index: 0, isFirstBlock: true, checkbox: nil)]
            ])
    }

    @Test
    func codeAndRawBlocksKeepTheirText() {
        let snapshot = PresentationFixture.snapshot("```swift\nlet a\n```\n\n<div>\n")
        #expect(snapshot.blocks.map(\.kind) == [.codeBlock(language: "swift"), .raw])
        #expect(snapshot.blocks.map(\.text) == ["let a\n", "<div>"])
        #expect(snapshot.blocks[1].runs.first?.decorations == [.raw])
    }

    @Test
    func transcludedContentIsGeneratedAndReadOnly() {
        let content: [Block] = [
            .paragraph(Paragraph(inlines: [.text("shown "), .strong([.text("here")])], span: SourceSpan(start: .start, end: .start))),
            .list(ListBlock(kind: .unordered, items: [ListItem(blocks: [.paragraph(Paragraph(inlines: [.text("item")]))]), ListItem(blocks: [])]))
        ]
        let analyzer = DocumentAnalyzer(theme: Self.theme, transclusions: { _ in return content })
        let snapshot = PresentationFixture.snapshot("Intro\n\n[Label *x*](t.md) <!-- transclude -->\n", analyzer: analyzer)
        #expect(snapshot.blocks.map(\.kind) == [.paragraph, .transclusion, .paragraph, .paragraph, .paragraph])
        let frame = snapshot.blocks[1]
        #expect(frame.text == "Label x")
        #expect(frame.isGenerated == false)
        #expect(frame.runs.first?.decorations == [.link(destination: "t.md", address: .path("t.md", anchor: nil))])
        let generated = Array(snapshot.blocks[2...])
        #expect(generated.allSatisfy { $0.isGenerated == true && $0.source == nil && $0.containers.first == .transclusion } == true)
        #expect(generated.map(\.text) == ["shown here", "item", ""])
        #expect(generated[0].runs[1].textStyle.fontWeight == .bold)
        #expect(snapshot.sourceOffset(at: PresentationPosition(block: 2, offset: 1)) == nil)
    }

    @Test
    func handBuiltBlocksWithoutSourcesStillPresent() {
        let content = Document(blocks: [
            .quote([.paragraph(Paragraph(inlines: [.text("quoted"), .lineBreak(nil), .image(Image(rawSource: "i.png", altText: [.text("alt")]))]))]),
            .table(Table(rows: [TableRow(.rule), TableRow(.cells([TableCell(inlines: [.text("c")])]))])),
            .thematicBreak(nil),
            .paragraph(
                Paragraph(inlines: [
                    .underline([.text("u")]), .strikethrough([.text("s")]), .emphasis([.text("e")]),
                    .lineBreak(SourceSpan(start: .start, end: SourceLocation(utf8Offset: 2, line: 1, column: 3))), .raw(RawInline(format: .org, text: "@@x@@"))
                ])),
            .list(ListBlock(kind: .unordered, items: [ListItem(blocks: [], span: SourceSpan(start: .start, end: SourceLocation(utf8Offset: 1, line: 1, column: 2)))])),
            .transclusion(TransclusionBlock(link: Link(rawDestination: "t.md", label: [])))
        ])
        let snapshot = PresentationSnapshot(document: PresentationFixture.uri, revision: .initial, content: content, origins: [])
        #expect(snapshot.blocks.map(\.kind) == [.paragraph, .table(rows: [.rule, .cells(runCounts: [1])]), .thematicBreak, .paragraph, .paragraph, .transclusion])
        #expect(snapshot.blocks[4].source == 0 ..< 1)
        #expect(snapshot.blocks[4].containers == [.listItem(kind: .unordered, index: 0, isFirstBlock: true, checkbox: nil)])
        #expect(snapshot.blocks[0].containers == [.quote])
        #expect(snapshot.blocks[0].text == "quoted\nalt")
        #expect(snapshot.blocks[0].runs.last?.decorations == [.image(source: "i.png")])
        #expect(snapshot.blocks[3].text == "use\n@@x@@")
        #expect(snapshot.blocks[3].runs[3].origins == [TextOrigin(text: 0 ..< 1, source: 0 ..< 2)])
        #expect(snapshot.blocks[3].runs[4].decorations == [.raw])
        #expect(snapshot.content == content)
    }

    @Test
    func aTablesRunsKnowTheirCells() throws {
        let source = "Text\n| *a* b |  | [[x][l]] |\n|---+--|\n| é\n#+TBLFM: $1=2\n"
        let snapshot = PresentationFixture.snapshot(source, format: .org)
        #expect(snapshot.blocks.map(\.kind) == [.paragraph, .table(rows: [.cells(runCounts: [2, 0, 1]), .rule, .cells(runCounts: [1])])])
        let table = snapshot.blocks[1]
        #expect(table.runs.map(\.text) == ["a", " b", "l", "é"])
        #expect(table.runs[2].decorations.count == 1)
        let bytes = Array(source.utf8)
        for run in table.runs {
            #expect(run.origins.map { String(decoding: bytes[$0.source], as: UTF8.self) } == [run.text])
        }
        #expect(table.source.map { String(decoding: bytes[$0], as: UTF8.self) } == "| *a* b |  | [[x][l]] |\n|---+--|\n| é")
    }

    @Test
    func transclusionsInsideTranscludedContentArentExpandedAgain() {
        // Content that always transcludes itself would recurse without end.
        let nested = Block.transclusion(TransclusionBlock(link: Link(rawDestination: "a.md", label: [.text("again")])))
        let analyzer = DocumentAnalyzer(transclusions: { _ in return [nested] })
        let snapshot = PresentationFixture.snapshot("[A](a.md) <!-- transclude -->\n", analyzer: analyzer)
        #expect(snapshot.blocks.map(\.kind) == [.transclusion, .transclusion])
        #expect(snapshot.blocks.map(\.isGenerated) == [false, true])
        #expect(snapshot.blocks.last?.text == "again")
    }
}
