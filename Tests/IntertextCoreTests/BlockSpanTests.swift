import Testing

@testable import IntertextCore

struct BlockSpanTests {

    private let span = SourceSpan(start: .start, end: IntertextCore.SourceLocation(utf8Offset: 3, line: 1, column: 4))

    @Test
    func everyBlockReportsItsSpan() {
        let link = Link(rawDestination: "a.md", label: [])
        let blocks: [Block] = [
            .heading(Heading(level: 1, title: [], span: self.span)),
            .paragraph(Paragraph(inlines: [], span: self.span)),
            .list(ListBlock(kind: .unordered, items: [], span: self.span)),
            .codeBlock(CodeBlock(text: "", span: self.span)),
            .table(Table(rows: [], span: self.span)),
            .thematicBreak(self.span),
            .transclusion(TransclusionBlock(link: link, span: self.span)),
            .raw(RawBlock(format: .markdown, text: "", span: self.span))
        ]
        #expect(blocks.allSatisfy { $0.span == self.span } == true)
        #expect(Block.quote([]).span == nil)
    }
}
