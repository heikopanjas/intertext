import Foundation
import Testing

@testable import IntertextCore

/// Moving every source position in a block by a shift.
struct SourceShiftTests {

    private static let shift = SourceShift(offset: 10, line: 2)

    private static func span(_ start: Int, _ end: Int) -> SourceSpan {
        return SourceSpan(start: SourceLocation(utf8Offset: start, line: 1, column: start + 1), end: SourceLocation(utf8Offset: end, line: 1, column: end + 1))
    }

    private static func moved(_ start: Int, _ end: Int) -> SourceSpan {
        return SourceSpan(
            start: SourceLocation(utf8Offset: start + 10, line: 3, column: start + 1), end: SourceLocation(utf8Offset: end + 10, line: 3, column: end + 1))
    }

    private static func inlines(_ span: (Int, Int) -> SourceSpan) -> [Inline] {
        let link = Link(rawDestination: "x", label: [.text("l")], span: span(0, 1), destinationSpan: span(1, 2))
        return [
            .text("t"), .code("c"), .emphasis([.lineBreak(span(2, 3))]), .strong([.raw(RawInline(format: .org, text: "r", span: span(3, 4)))]),
            .underline([.link(link)]), .strikethrough([.image(Image(rawSource: "i", altText: [.lineBreak(span(4, 5))], span: span(5, 6)))])
        ]
    }

    private static func blocks(_ span: (Int, Int) -> SourceSpan) -> [Block] {
        let item = ListItem(blocks: [.paragraph(Paragraph(inlines: Self.inlines(span), span: span(0, 6)))], span: span(0, 7))
        let rows = [TableRow(.cells([TableCell(inlines: Self.inlines(span), span: span(3, 5))]), span: span(3, 6)), TableRow(.rule, span: span(6, 7))]
        return [
            .heading(Heading(level: 1, title: Self.inlines(span), span: span(0, 8))),
            .list(ListBlock(kind: .unordered, items: [item], span: span(0, 9))),
            .codeBlock(CodeBlock(text: "c", span: span(1, 2))),
            .quote([.thematicBreak(span(2, 3)), .table(Table(rows: rows, span: span(3, 7)))]),
            .transclusion(TransclusionBlock(link: Link(rawDestination: "t", label: [], span: span(4, 5)), span: span(4, 6))),
            .verbatim(VerbatimBlock(text: "v", span: span(5, 6))),
            .raw(RawBlock(format: .markdown, text: "r", span: span(6, 7))),
            .thematicBreak(nil)
        ]
    }

    @Test
    func everyPositionMoves() {
        #expect(Self.blocks(Self.span).map { $0.shifted(by: Self.shift) } == Self.blocks(Self.moved))
        #expect(Diagnostic(severity: .note, message: "m", span: Self.span(1, 2)).shifted(by: Self.shift).span == Self.moved(1, 2))
    }

    @Test
    func shiftsBetweenLocations() {
        let shift = SourceShift(from: SourceLocation(utf8Offset: 5, line: 2, column: 1), to: SourceLocation(utf8Offset: 15, line: 4, column: 1))
        #expect(shift == Self.shift)
        #expect(shift.isZero == false)
        #expect(SourceShift(offset: 0, line: 0).isZero == true)
        #expect(SourceShift(offset: 0, line: 1).isZero == false)
        #expect(shift.apply(to: nil) == nil)
    }
}
