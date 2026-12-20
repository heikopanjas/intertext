import IntertextCore
import Testing

@testable import IntertextOrg

/// `#+TRANSCLUDE:` lines in the org syntax tree.
struct OrgTransclusionParserTests {

    private func tree(_ source: String) -> OrgSyntaxTree {
        return OrgParser().syntaxTree(source)
    }

    private func transclusion(_ source: String) -> OrgTransclusion? {
        guard case .transclusion(let transclusion)? = self.tree(source).nodes.first else {
            return nil
        }
        return transclusion
    }

    @Test
    func linkOptionsAndSpans() throws {
        let source = "#+TRANSCLUDE: [[file:a.org::*H][A]]  :only-contents :lines 3-5  \n"
        let tree = self.tree(source)
        let transclusion = try #require(self.transclusion(source))
        let link = try #require(transclusion.link)
        #expect(link.target == "file:a.org::*H")
        #expect(transclusion.options == ":only-contents :lines 3-5")
        #expect(tree.text(of: try #require(transclusion.optionsSpan)) == ":only-contents :lines 3-5")
        #expect(tree.text(of: link.span) == "[[file:a.org::*H][A]]")
        #expect(transclusion.text == "#+TRANSCLUDE: [[file:a.org::*H][A]]  :only-contents :lines 3-5  ")
        #expect(tree.text(of: transclusion.fullSpan) == source[...])
    }

    @Test
    func keyIsCaseInsensitiveAndOptionsAreOptional() throws {
        let transclusion = try #require(self.transclusion("#+transclude: [[id:x]]"))
        #expect(transclusion.link?.target == "id:x")
        #expect(transclusion.options == "")
        #expect(transclusion.optionsSpan == nil)
    }

    @Test(arguments: ["#+TRANSCLUDE:", "#+TRANSCLUDE: no link [[id:x]]", "#+TRANSCLUDE: [[unterminated"])
    func valuesNotStartingWithALinkHaveNone(source: String) throws {
        let transclusion = try #require(self.transclusion(source))
        #expect(transclusion.link == nil)
        #expect(transclusion.options == "")
    }

    @Test
    func transclusionsAreNotKeywordsAndDontTakeAffiliation() {
        let nodes = self.tree("#+NAME: n\n#+TRANSCLUDE: [[id:x]]\nText.").nodes
        guard case .keyword(let name) = nodes[0], case .transclusion = nodes[1] else {
            Issue.record("expected a keyword, then a transclusion")
            return
        }
        #expect(name.isAttachedToNextElement == false)
    }

    @Test
    func roundTrips() {
        let source = "#+TRANSCLUDE: [[id:x][X]] :intertext-display excerpt 20\r\n#+TRANSCLUDE: nothing\n"
        #expect(self.tree(source).reconstructedSource == source)
    }
}
