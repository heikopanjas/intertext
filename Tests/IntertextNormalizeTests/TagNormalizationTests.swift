import IntertextCore
import IntertextMarkdown
import IntertextOrg
import Testing

@testable import IntertextNormalize

/// File tags from org `#+FILETAGS:` lines and Markdown front matter, and a note's plain text.
struct TagNormalizationTests {
    func org(_ source: String) -> Document {
        return Normalizer().normalize(org: OrgParser().syntaxTree(source)).document
    }

    func markdown(_ source: String) -> Document {
        return Normalizer().normalize(markdown: MarkdownParser().syntaxTree(source)).document
    }

    @Test func everyFileTagsLineAddsItsTagsInOrder() {
        let document = self.org("#+FILETAGS: :einkauf:wochenende:\n#+filetags: :wochenende:haushalt: \n#+FILETAGS: : spaced :\n\nText\n")
        #expect(document.metadata.tags == ["einkauf", "wochenende", "haushalt", "spaced"])
        #expect(document.metadata.fields["filetags"] == ": spaced :")
    }

    /// Emacs splits at white space too, checked with org 9.8.7.
    @Test(arguments: [("@Trash foo", ["@Trash", "foo"]), (":a:b c:", ["a", "b", "c"]), ("a-b:c", ["a-b", "c"]), (":a:\t:b:", ["a", "b"]), (" ", [])])
    func fileTagsAreSplitAsInOrg(value: String, tags: [String]) {
        #expect(self.org("#+FILETAGS: \(value)\n").metadata.tags == tags)
    }

    @Test func documentWithoutFileTagsHasNone() {
        #expect(self.org("#+TITLE: Note\n").metadata.tags.isEmpty == true)
        #expect(self.markdown("---\ntitle: Note\n---\n").metadata.tags.isEmpty == true)
    }

    @Test func frontMatterTagsAreSplitOnCommas() {
        let document = self.markdown("---\ntags: shopping,  weekend , ,shopping\n---\n# Note\n")
        #expect(document.metadata.tags == ["shopping", "weekend"])
    }

    @Test func headingTagsStayOnTheirHeadings() {
        let document = self.org("#+FILETAGS: :file:\n* Heading :heading:\n")
        #expect(document.metadata.tags == ["file"])
    }

    @Test func notePlainTextLeavesOutTheMetadata() {
        let source = """
            :PROPERTIES:
            :ID:       3b6f0c2e-9a41-4d7b-8c15-2e7f4a9b6d10
            :CREATED:  [2026-12-20 Sun 15:27]
            :END:
            #+TITLE: Weekend shopping
            #+CATEGORY: Household
            #+FILETAGS: :shopping:weekend:

            - [ ] Milk
            - [X] Bread
            - [ ] Potatoes, 2 kg

            """
        #expect(self.org(source).plainText == "Milk\nBread\nPotatoes, 2 kg")
    }
}
