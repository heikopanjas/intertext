import Foundation
import Testing

@testable import IntertextCore

struct PlainTextTests {
    @Test func inlinesReadAsTheirVisibleText() {
        let inlines: [Inline] = [
            .text("a "), .emphasis([.text("b")]), .strong([.text("c")]), .underline([.text("d")]), .strikethrough([.text("e")]), .code("f"),
            .link(Link(rawDestination: "x", label: [.text("g")])), .image(Image(rawSource: "y", altText: [.text("h")])), .lineBreak(nil),
            .raw(RawInline(format: .markdown, text: "<b>")), .text("i")
        ]
        #expect(inlines.plainText == "a bcdefgh i")
    }

    @Test func documentReadsOneBlockPerLine() {
        let document = Document(
            metadata: Metadata(fields: ["title": "Not included"]),
            blocks: [
                .heading(Heading(level: 1, title: [.text("Title")])),
                .paragraph(Paragraph(inlines: [.text("Body "), .strong([.text("text")])])),
                .list(
                    ListBlock(
                        kind: .unordered,
                        items: [
                            ListItem(blocks: [.paragraph(Paragraph(inlines: [.text("One")]))], checkbox: .checked),
                            ListItem(blocks: [
                                .paragraph(Paragraph(inlines: [.text("Two")])),
                                .list(ListBlock(kind: .ordered(start: 1), items: [ListItem(blocks: [.paragraph(Paragraph(inlines: [.text("Nested")]))])]))
                            ])
                        ])),
                .codeBlock(CodeBlock(language: "swift", text: "let a = 1\nlet b = 2\n")),
                .quote([.paragraph(Paragraph(inlines: [.text("Quoted")]))]),
                .table(
                    Table(rows: [
                        TableRow(.cells([TableCell(inlines: [.text("a")]), TableCell(inlines: [.strong([.text("b")])])])), TableRow(.rule),
                        TableRow(.cells([TableCell(inlines: [.text("c")]), TableCell(inlines: [.text("d")])]))
                    ])),
                .thematicBreak(nil),
                .transclusion(TransclusionBlock(link: Link(rawDestination: "id:x", label: [.text("Shown")]))),
                .verbatim(VerbatimBlock(text: "plain\ntext")),
                .raw(RawBlock(format: .org, text: "#+BEGIN_QUOTE")),
                .paragraph(Paragraph(inlines: []))
            ])
        #expect(document.plainText == "Title\nBody text\nOne\nTwo\nNested\nlet a = 1\nlet b = 2\nQuoted\na\tb\nc\td\nShown\nplain\ntext")
    }

    @Test func emptyDocumentHasNoText() {
        #expect(Document().plainText == "")
    }
}
