import IntertextCore
import Testing

@testable import IntertextMarkdown

/// The trailing `<!-- id: … -->` comment on ATX headings.
struct MarkdownHeadingIDCommentTests {

    private func tree(_ source: String) -> MarkdownSyntaxTree {
        return MarkdownSyntaxTree(source: source, nodes: MarkdownBlockParser().parse(source))
    }

    private func heading(_ source: String) -> MarkdownHeading? {
        guard case .heading(let heading)? = self.tree(source).nodes.first else {
            return nil
        }
        return heading
    }

    @Test
    func commentIsSeparatedFromTheTitle() throws {
        let source = "## Typography <!-- id: 8c47e1d2 -->  "
        let tree = self.tree(source)
        let heading = try #require(self.heading(source))
        let comment = try #require(heading.idComment)
        #expect(comment.id == "8c47e1d2")
        #expect(tree.text(of: comment.idSpan) == "8c47e1d2")
        #expect(tree.text(of: comment.span) == "<!-- id: 8c47e1d2 -->")
        #expect(tree.text(of: heading.titleSpan) == "Typography")
        #expect(tree.text(of: heading.span) == source[...])
    }

    @Test
    func commentAfterAClosingSequence() throws {
        let source = "# Title ## <!--id:abc-->"
        let tree = self.tree(source)
        let heading = try #require(self.heading(source))
        #expect(heading.idComment?.id == "abc")
        #expect(tree.text(of: heading.titleSpan) == "Title")
        #expect(heading.closingSequenceSpan.flatMap { tree.text(of: $0) } == "##")
    }

    @Test
    func headingWithOnlyAComment() throws {
        let heading = try #require(self.heading("# <!-- id: a -->"))
        #expect(heading.idComment?.id == "a")
        #expect(heading.title.isEmpty == true)
    }

    @Test
    func lastCommentWinsAndEarlierAngleBracketsStayInTheTitle() throws {
        let source = "# a < b <!-- note --> <!-- id: x -->"
        let tree = self.tree(source)
        let heading = try #require(self.heading(source))
        #expect(heading.idComment?.id == "x")
        #expect(tree.text(of: heading.titleSpan) == "a < b <!-- note -->")
    }

    @Test(arguments: [
        "# Title<!-- id: x -->",
        "# Title <!-- note: x -->",
        "# Title <!-- id: x y -->",
        "# Title <!-- id: -->",
        "# Title <!-- id: x --> after",
        "# Title <!-- id: x",
        "# Title < no comment"
    ])
    func otherCommentsStayInTheTitle(source: String) throws {
        let heading = try #require(self.heading(source))
        #expect(heading.idComment == nil)
    }

    @Test
    func commentWithoutASpaceBeforeItDoesNotMakeAHeading() {
        let nodes = self.tree("#<!-- id: x -->").nodes
        guard case .heading = nodes.first else {
            return
        }
        Issue.record("expected no heading")
    }
}
