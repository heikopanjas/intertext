import IntertextCore
import Testing

@testable import IntertextOrg

struct OrgNodeTests {

    private static let span = SourceSpan(start: .start, end: .start)

    @Test
    func fullSpanDispatchesForEveryCase() {
        let heading = OrgHeading(level: 1, markerSpan: Self.span, title: [], titleSpan: Self.span, span: Self.span, fullSpan: Self.span)
        let paragraph = OrgParagraph(inlines: [], span: Self.span, fullSpan: Self.span)
        let sourceBlock = OrgSourceBlock(
            headerArguments: "", headerArgumentsSpan: nil, body: "", bodySpan: nil,
            indentation: 0, beginSpan: Self.span, endSpan: nil, span: Self.span, fullSpan: Self.span
        )
        let blank = OrgBlankLines(lineCount: 1, span: Self.span)
        let unknown = OrgUnknownLines(text: "x", span: Self.span, fullSpan: Self.span)

        #expect(OrgNode.heading(heading).fullSpan == Self.span)
        #expect(OrgNode.paragraph(paragraph).fullSpan == Self.span)
        #expect(OrgNode.sourceBlock(sourceBlock).fullSpan == Self.span)
        #expect(OrgNode.blank(blank).fullSpan == Self.span)
        #expect(OrgNode.unknown(unknown).fullSpan == Self.span)
        #expect(blank.fullSpan == blank.span)
    }

    @Test
    func nodeEnumEquatableDistinguishesCases() {
        let heading = OrgHeading(level: 1, markerSpan: Self.span, title: [], titleSpan: Self.span, span: Self.span, fullSpan: Self.span)
        let paragraph = OrgParagraph(inlines: [], span: Self.span, fullSpan: Self.span)
        #expect(OrgNode.heading(heading) == OrgNode.heading(heading))
        #expect(OrgNode.heading(heading) != OrgNode.paragraph(paragraph))
    }

    @Test
    func orgTextEquatable() {
        let a = OrgText(text: "a", span: Self.span)
        let b = OrgText(text: "a", span: Self.span)
        let c = OrgText(text: "b", span: Self.span)
        #expect(a == b)
        #expect(a != c)
    }

    @Test
    func orgLinkStoresAllFieldsAndIsEquatable() {
        let target = OrgLink(target: "dest", targetSpan: Self.span, label: [.text(OrgText(text: "l", span: Self.span))], labelSpan: Self.span, span: Self.span)
        #expect(target.target == "dest")
        #expect(target.label == [.text(OrgText(text: "l", span: Self.span))])

        let same = OrgLink(target: "dest", targetSpan: Self.span, label: [.text(OrgText(text: "l", span: Self.span))], labelSpan: Self.span, span: Self.span)
        let different = OrgLink(target: "other", targetSpan: Self.span, label: [], labelSpan: nil, span: Self.span)
        #expect(target == same)
        #expect(target != different)
        #expect(OrgInline.link(target) == OrgInline.link(same))
        #expect(OrgInline.link(target) != OrgInline.text(OrgText(text: "x", span: Self.span)))
    }

    @Test
    func orgParserConfigurationDefaultsToTodoAndDone() {
        #expect(OrgParserConfiguration.default.todoKeywords == ["TODO", "DONE"])
        #expect(OrgParserConfiguration.default == OrgParserConfiguration())
        #expect(OrgParserConfiguration(todoKeywords: ["X"]) != OrgParserConfiguration.default)
    }

    @Test
    func orgSyntaxTreeDefaultsToEmptyNodesAndDiagnostics() {
        let tree = OrgSyntaxTree(source: "abc")
        #expect(tree.nodes.isEmpty == true)
        #expect(tree.diagnostics.isEmpty == true)
        #expect(tree == OrgSyntaxTree(source: "abc"))
    }

    @Test
    func orgSyntaxTreeTextOfOutOfRangeSpanReturnsNil() {
        let tree = OrgSyntaxTree(source: "abc")
        let span = SourceSpan(start: .start, end: SourceLocation(utf8Offset: 100, line: 1, column: 100))
        #expect(tree.text(of: span) == nil)
    }

    @Test
    func orgSyntaxTreeReconstructedSourceIsEmptyForEmptyTree() {
        let tree = OrgSyntaxTree(source: "")
        #expect(tree.reconstructedSource == "")
    }

    @Test
    func reconstructedSourceTreatsAnOutOfRangeNodeSpanAsEmpty() {
        // A hand-built tree, not one produced by the parser: exercises the
        // `?? ""` fallback that a well-formed parse never reaches.
        let outOfRange = SourceSpan(start: .start, end: SourceLocation(utf8Offset: 100, line: 1, column: 100))
        let node = OrgNode.unknown(OrgUnknownLines(text: "abc", span: outOfRange, fullSpan: outOfRange))
        let tree = OrgSyntaxTree(source: "abc", nodes: [node])
        #expect(tree.reconstructedSource == "")
    }
}
