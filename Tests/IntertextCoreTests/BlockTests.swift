import Testing

@testable import IntertextCore

struct BlockTests {

    @Test
    func headingDefaultsToNoTodoKeywordAndNoTags() {
        let heading = Heading(level: 1, title: [.text("Title")])
        #expect(heading.todoKeyword == nil)
        #expect(heading.tags.isEmpty == true)
        #expect(heading.span == nil)
    }

    @Test
    func headingRetainsExplicitTodoKeywordAndTags() {
        let heading = Heading(level: 2, title: [.text("Ship it")], todoKeyword: "TODO", tags: ["work", "urgent"])
        #expect(heading.todoKeyword == "TODO")
        #expect(heading.tags == ["work", "urgent"])
    }

    @Test
    func headingEquatableComparesAllFields() {
        let a = Heading(level: 1, title: [.text("A")], todoKeyword: "TODO")
        let b = Heading(level: 1, title: [.text("A")], todoKeyword: "TODO")
        let c = Heading(level: 1, title: [.text("A")], todoKeyword: "DONE")
        #expect(a == b)
        #expect(a != c)
    }

    @Test
    func codeBlockDefaultsToNoInfo() {
        let block = CodeBlock(text: "let x = 1")
        #expect(block.language == nil)
        #expect(block.info == nil)
    }

    @Test
    func codeBlockRetainsExplicitInfoAndLanguage() {
        let block = CodeBlock(language: "swift", info: "swift :results none", text: "let x = 1")
        #expect(block.language == "swift")
        #expect(block.info == "swift :results none")
    }

    @Test
    func codeBlockEquatableComparesAllFields() {
        let a = CodeBlock(language: "swift", text: "x")
        let b = CodeBlock(language: "swift", text: "x")
        let c = CodeBlock(language: "js", text: "x")
        #expect(a == b)
        #expect(a != c)
    }

    @Test
    func paragraphListThematicBreakRawBlockAndTableRoundTrip() {
        let paragraph = Paragraph(inlines: [.text("hi")])
        #expect(paragraph.inlines == [.text("hi")])
        #expect(paragraph.span == nil)

        let item = ListItem(blocks: [.paragraph(paragraph)])
        let list = ListBlock(kind: .unordered, items: [item])
        #expect(list.kind == .unordered)
        #expect(list.items == [item])
        #expect(ListKind.ordered(start: 1) != ListKind.unordered)
        #expect(ListKind.ordered(start: 1) != ListKind.ordered(start: 2))

        let table = Table(rows: [TableRow(.cells([TableCell(inlines: [.text("a")])]))])
        #expect(table.rows.map(\.cells) == [[TableCell(inlines: [.text("a")])]])

        let raw = RawBlock(format: .org, text: "raw text")
        #expect(raw.format == .org)
        #expect(SourceFormat.markdown != SourceFormat.org)
        #expect(SourceFormat.unknown("foo") == SourceFormat.unknown("foo"))
        #expect(SourceFormat.unknown("foo") != SourceFormat.unknown("bar"))

        let span = SourceSpan(start: .start, end: .start)
        #expect(Block.thematicBreak(span) == Block.thematicBreak(span))
        #expect(Block.thematicBreak(nil) != Block.thematicBreak(span))
        #expect(Block.quote([.paragraph(paragraph)]) == Block.quote([.paragraph(paragraph)]))
        #expect(Block.heading(Heading(level: 1, title: [])) != Block.paragraph(paragraph))
        #expect(Block.list(list) == Block.list(list))
        #expect(Block.codeBlock(CodeBlock(text: "x")) == Block.codeBlock(CodeBlock(text: "x")))
        #expect(Block.table(table) == Block.table(table))
        #expect(Block.raw(raw) == Block.raw(raw))
    }
}
