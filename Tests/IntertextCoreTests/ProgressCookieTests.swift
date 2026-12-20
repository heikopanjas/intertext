import Testing

@testable import IntertextCore

struct ProgressCookieTests {
    @Test(arguments: [
        ("[/]", ProgressCookie.Kind.fraction), ("[2/3]", .fraction), ("[10/12]", .fraction), ("[%]", .percent), ("[66%]", .percent),
        ("[100%]", .percent)
    ])
    func cookiesAreRecognized(text: String, kind: ProgressCookie.Kind) {
        #expect(ProgressCookie.kind(of: Substring(text)) == kind)
    }

    @Test(arguments: ["[]", "[ ]", "[X]", "2/3", "[2/3", "2/3]", "[a/3]", "[2/b]", "[2/]", "[/3]", "[1/2/3]", "[a%]", "[%%]", "[٣/٤]", "word"])
    func otherTextIsNoCookie(text: String) {
        #expect(ProgressCookie.kind(of: Substring(text)) == nil)
    }

    @Test func shiftingMovesTheSpan() {
        let span = SourceSpan(start: SourceLocation(utf8Offset: 2, line: 1, column: 3), end: SourceLocation(utf8Offset: 7, line: 1, column: 8))
        let cookie = ProgressCookie(kind: .fraction, span: span)
        let shifted = cookie.shifted(by: SourceShift(offset: 10, line: 2))
        #expect(shifted.kind == .fraction)
        #expect(shifted.span?.start == SourceLocation(utf8Offset: 12, line: 3, column: 3))
        #expect(ProgressCookie(kind: .percent).shifted(by: SourceShift(offset: 1, line: 0)).span == nil)
    }

    @Test func checkboxesAndCookiesShiftWithTheirBlocks() {
        let span = SourceSpan(start: SourceLocation(utf8Offset: 0, line: 1, column: 1), end: SourceLocation(utf8Offset: 3, line: 1, column: 4))
        let item = ListItem(blocks: [], checkbox: .partial, checkboxSpan: span, progress: ProgressCookie(kind: .fraction, span: span), span: span)
        let heading = Heading(level: 1, title: [], progress: ProgressCookie(kind: .percent, span: span), span: span)
        let shift = SourceShift(offset: 5, line: 1)
        guard case .list(let list) = Block.list(ListBlock(kind: .unordered, items: [item])).shifted(by: shift),
            case .heading(let shiftedHeading) = Block.heading(heading).shifted(by: shift)
        else {
            Issue.record("blocks changed their kind")
            return
        }
        #expect(list.items[0].checkbox == .partial)
        #expect(list.items[0].checkboxSpan?.start.utf8Offset == 5)
        #expect(list.items[0].progress?.span?.start.utf8Offset == 5)
        #expect(shiftedHeading.progress?.span?.end.utf8Offset == 8)
    }
}
