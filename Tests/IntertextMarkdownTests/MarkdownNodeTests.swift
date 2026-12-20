import IntertextCore
import Testing

@testable import IntertextMarkdown

struct MarkdownNodeTests {

    private static let span = SourceSpan(start: .start, end: .start)

    @Test
    func fullSpanDispatchesForEveryCase() {
        let heading = MarkdownHeading(level: 1, markerSpan: Self.span, title: [], titleSpan: Self.span, indentation: 0, span: Self.span, fullSpan: Self.span)
        let paragraph = MarkdownParagraph(inlines: [], span: Self.span, fullSpan: Self.span)
        let fenced = MarkdownFencedCodeBlock(
            fenceCharacter: "`", fenceLength: 3, indentation: 0, infoString: "", infoStringSpan: nil,
            body: "", bodySpan: nil, openingFenceSpan: Self.span, closingFenceSpan: nil, span: Self.span, fullSpan: Self.span
        )
        let blank = MarkdownBlankLines(lineCount: 1, span: Self.span)
        let unknown = MarkdownUnknownLines(text: "x", span: Self.span, fullSpan: Self.span)

        #expect(MarkdownNode.heading(heading).fullSpan == Self.span)
        #expect(MarkdownNode.paragraph(paragraph).fullSpan == Self.span)
        #expect(MarkdownNode.fencedCodeBlock(fenced).fullSpan == Self.span)
        #expect(MarkdownNode.blank(blank).fullSpan == Self.span)
        #expect(MarkdownNode.unknown(unknown).fullSpan == Self.span)
        #expect(blank.fullSpan == blank.span)
    }

    @Test
    func nodeEnumEquatableDistinguishesCases() {
        let heading = MarkdownHeading(level: 1, markerSpan: Self.span, title: [], titleSpan: Self.span, indentation: 0, span: Self.span, fullSpan: Self.span)
        let paragraph = MarkdownParagraph(inlines: [], span: Self.span, fullSpan: Self.span)
        #expect(MarkdownNode.heading(heading) == MarkdownNode.heading(heading))
        #expect(MarkdownNode.heading(heading) != MarkdownNode.paragraph(paragraph))
    }

    @Test
    func markdownTextEquatable() {
        let a = MarkdownText(text: "a", span: Self.span)
        let b = MarkdownText(text: "a", span: Self.span)
        let c = MarkdownText(text: "b", span: Self.span)
        #expect(a == b)
        #expect(a != c)
    }

    @Test
    func markdownLinkStoresAllFieldsAndIsEquatable() {
        let link = MarkdownLink(
            label: [.text(MarkdownText(text: "l", span: Self.span))], labelSpan: Self.span,
            destination: "dest", destinationSpan: Self.span, title: "t", titleSpan: Self.span, span: Self.span
        )
        #expect(link.destination == "dest")
        #expect(link.title == "t")

        let same = link
        let different = MarkdownLink(label: [], labelSpan: Self.span, destination: "other", destinationSpan: Self.span, span: Self.span)
        #expect(link == same)
        #expect(link != different)
        #expect(MarkdownInline.link(link) == MarkdownInline.link(same))
        #expect(MarkdownInline.link(link) != MarkdownInline.text(MarkdownText(text: "x", span: Self.span)))
    }

    @Test
    func markdownSyntaxTreeDefaultsToEmptyNodesAndDiagnostics() {
        let tree = MarkdownSyntaxTree(source: "abc")
        #expect(tree.nodes.isEmpty == true)
        #expect(tree.diagnostics.isEmpty == true)
        #expect(tree == MarkdownSyntaxTree(source: "abc"))
    }

    @Test
    func markdownSyntaxTreeTextOfOutOfRangeSpanReturnsNil() {
        let tree = MarkdownSyntaxTree(source: "abc")
        let span = SourceSpan(start: .start, end: SourceLocation(utf8Offset: 100, line: 1, column: 100))
        #expect(tree.text(of: span) == nil)
    }

    @Test
    func markdownSyntaxTreeReconstructedSourceIsEmptyForEmptyTree() {
        let tree = MarkdownSyntaxTree(source: "")
        #expect(tree.reconstructedSource == "")
    }

    @Test
    func reconstructedSourceTreatsAnOutOfRangeNodeSpanAsEmpty() {
        let outOfRange = SourceSpan(start: .start, end: SourceLocation(utf8Offset: 100, line: 1, column: 100))
        let node = MarkdownNode.unknown(MarkdownUnknownLines(text: "abc", span: outOfRange, fullSpan: outOfRange))
        let tree = MarkdownSyntaxTree(source: "abc", nodes: [node])
        #expect(tree.reconstructedSource == "")
    }
}
