import IntertextCore
import Testing

@testable import IntertextMarkdown

/// Intertext's ID and transclusion comments inside paragraphs, and ID lines.
struct MarkdownIntertextCommentTests {

    private func tree(_ source: String) -> MarkdownSyntaxTree {
        return MarkdownParser().syntaxTree(source)
    }

    private func inlines(_ source: String) -> [MarkdownInline] {
        guard case .paragraph(let paragraph)? = self.tree(source).nodes.first else {
            return []
        }
        return paragraph.inlines
    }

    @Test
    func idCommentInsideAParagraph() throws {
        let source = "Text <!--id:5d1e--> more"
        let tree = self.tree(source)
        let inlines = self.inlines(source)
        #expect(inlines.count == 3)
        guard case .idComment(let comment) = inlines[1] else {
            Issue.record("expected an id comment")
            return
        }
        #expect(comment.id == "5d1e")
        #expect(comment.text == "<!--id:5d1e-->")
        #expect(tree.text(of: comment.idSpan) == "5d1e")
        #expect(inlines[1].span == comment.span)
    }

    @Test
    func transclusionMarkerWithOptions() throws {
        let source = "[A](a.md) <!-- transclude  excerpt 20  only-contents -->"
        let tree = self.tree(source)
        guard case .transclusionMarker(let marker)? = self.inlines(source).last else {
            Issue.record("expected a transclusion marker")
            return
        }
        #expect(marker.options == "excerpt 20  only-contents")
        #expect(tree.text(of: try #require(marker.optionsSpan)) == "excerpt 20  only-contents")
        #expect(marker.text == "<!-- transclude  excerpt 20  only-contents -->")
        #expect(self.inlines(source).last?.span == marker.span)
    }

    @Test
    func markerWithoutOptions() {
        guard case .transclusionMarker(let marker)? = self.inlines("[A](a.md) <!--transclude-->").last else {
            Issue.record("expected a transclusion marker")
            return
        }
        #expect(marker.options == "")
        #expect(marker.optionsSpan == nil)
    }

    @Test(arguments: [
        "x <!-- plain comment -->",
        "x <!-- transcluded -->",
        "x <!-- transclude never closed",
        "x <!-- id: -->",
        "x <!-- id: a b -->",
        "x <!- not a comment",
        "x < y",
        "[<!-- id: a -->](a.md)"
    ])
    func otherTextStaysText(source: String) {
        let intertext = self.inlines(source).contains { inline in
            switch inline {
                case .idComment:
                    return true
                case .transclusionMarker:
                    return true
                default:
                    return false
            }
        }
        #expect(intertext == false)
    }

    @Test
    func idLineBeforeABlock() throws {
        let source = "   <!-- id: 9b3f -->  \n```swift\nlet x = 1\n```\n"
        let tree = self.tree(source)
        guard case .idLine(let line) = tree.nodes[0] else {
            Issue.record("expected an id line")
            return
        }
        #expect(line.comment.id == "9b3f")
        #expect(tree.text(of: line.fullSpan) == "   <!-- id: 9b3f -->  \n")
        #expect(tree.text(of: line.span) == "   <!-- id: 9b3f -->  ")
    }

    @Test(arguments: ["    <!-- id: a -->", "<!-- id: a --> text", "<!-- note -->"])
    func otherCommentLinesAreNotIDLines(source: String) {
        guard case .idLine = self.tree(source).nodes.first else {
            return
        }
        Issue.record("expected no id line")
    }

    @Test
    func roundTrips() {
        let source = "<!-- id: a -->\n- item <!-- id: b -->\n\nText <!--id:c-->\r\n[A](a.md) <!-- transclude full -->\n"
        #expect(self.tree(source).reconstructedSource == source)
    }
}
