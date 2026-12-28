import IntertextCore
import Testing

@testable import IntertextIndex

/// Which parts of a document the index reads: links anywhere in the block tree, heading text
/// for titles and slugs, and `#+NAME:` labels.
struct IndexedContentTests {

    private let file = IndexFixtures.key("all.md")

    private func span(_ offset: Int) -> SourceSpan {
        let location = IntertextCore.SourceLocation(utf8Offset: offset, line: 1, column: offset + 1)
        return SourceSpan(start: location, end: location)
    }

    private func link(_ path: String) -> Inline {
        return .link(Link(rawDestination: path, label: [.text(path)], address: .path(path, anchor: nil), destinationSpan: self.span(0)))
    }

    @Test
    func linksAreFoundInEveryContainer() {
        let wrapped: [Inline] = [
            .emphasis([self.link("1.md")]),
            .strong([self.link("2.md")]),
            .underline([self.link("3.md")]),
            .strikethrough([self.link("4.md")]),
            .code("not a link"),
            .image(Image(rawSource: "x.png", altText: [.text("alt")])),
            .lineBreak(nil),
            .raw(RawInline(format: .markdown, text: "<b>"))
        ]
        let document = Document(blocks: [
            .heading(Heading(level: 1, title: [self.link("0.md")])),
            .paragraph(Paragraph(inlines: wrapped)),
            .list(ListBlock(kind: .unordered, items: [ListItem(blocks: [.paragraph(Paragraph(inlines: [self.link("5.md")]))])])),
            .quote([.paragraph(Paragraph(inlines: [self.link("6.md")]))]),
            .codeBlock(CodeBlock(text: "[x](7.md)")),
            .table(Table(rows: [TableRow(.rule), TableRow(.cells([TableCell(inlines: [self.link("8.md")])]))])),
            .thematicBreak(nil),
            .raw(RawBlock(format: .markdown, text: "[x](9.md)"))
        ])
        var index = DocumentIndex()
        index.update(file: self.file, document: document)
        #expect(index.links(from: self.file).map(\.rawDestination) == ["0.md", "1.md", "2.md", "3.md", "4.md", "5.md", "6.md", "8.md"])
        #expect(index.links(from: IndexFixtures.key("unknown.md")).isEmpty == true)
    }

    @Test
    func linksWithoutADestinationSpanAreNotIndexed() {
        let link = Link(rawDestination: "x.md", label: [], address: .path("x.md", anchor: nil))
        var index = DocumentIndex()
        index.update(file: self.file, document: Document(blocks: [.paragraph(Paragraph(inlines: [.link(link)]))]))
        #expect(index.links(from: self.file).isEmpty == true)
    }

    @Test
    func headingPlainTextFeedsTitlesAndSlugs() {
        let title: [Inline] = [
            .text("A "),
            .code("b"),
            .emphasis([.text(" c")]),
            .strong([.text(" d")]),
            .underline([.text(" e")]),
            .strikethrough([.text(" f")]),
            .lineBreak(nil),
            .link(Link(rawDestination: "x", label: [.text("g")])),
            .image(Image(rawSource: "i.png", altText: [.text(" h")])),
            .raw(RawInline(format: .org, text: "@@x@@"))
        ]
        var index = DocumentIndex()
        index.update(file: self.file, document: Document(blocks: [.heading(Heading(level: 1, title: title))]))
        #expect(index.summary(of: self.file)?.title == "A b c d e f g h")
        #expect(index.resolve(.anchor(.slug("a-b-c-d-e-f-g-h")), from: self.file).target.file == self.file)
    }

    @Test
    func documentIDClaims() {
        var index = DocumentIndex()
        index.update(file: self.file, document: Document(id: "doc"))
        #expect(index.files(claimingID: "doc") == [self.file])
    }
}
