import Foundation
import IntertextCore
import IntertextMarkdown
import IntertextNormalize
import IntertextOrg
import IntertextText

/// A structured document in one format, made of the same section over and over.
struct Sample {
    let name: String
    let format: SourceFormat
    let section: String
    /// A text in a paragraph of the section, where the benchmark types.
    let place: String

    /// The document with at least `size` bytes.
    func text(size: Int) -> String {
        return String(repeating: self.section, count: size / self.section.utf8.count + 1)
    }

    func document(_ text: String) -> SourceDocument {
        return SourceDocument(identity: SourceIdentity(uri: URL(fileURLWithPath: "/bench"), format: self.format, language: nil), text: TextSnapshot(text))
    }

    /// The offset of `place` in the section in the middle of `text`.
    func middle(of text: String) -> Int {
        let start = text.utf8.count / 2 / self.section.utf8.count * self.section.utf8.count
        return start + (self.section.range(of: self.place).map { self.section[..<$0.lowerBound].utf8.count } ?? 0)
    }

    /// The number of nodes `text` parses to.
    func parse(_ text: String) -> Int {
        return self.format == .org ? OrgParser().syntaxTree(text).nodes.count : MarkdownParser().syntaxTree(text).nodes.count
    }

    /// Normalizes `text` again on each call, without the time to parse it.
    func normalizer(_ text: String) -> () -> NormalizationResult {
        if self.format == .org {
            let tree = OrgParser().syntaxTree(text)
            return { return Normalizer().normalize(org: tree) }
        }
        let tree = MarkdownParser().syntaxTree(text)
        return { return Normalizer().normalize(markdown: tree) }
    }

    /// The first two say the same in both formats, so their times can be compared. The third is
    /// what notes look like that are written in org: IDs, TODO keywords, tags, checkboxes, and
    /// tables.
    static let all = [
        Sample(
            name: "Markdown", format: .markdown,
            section: """
                ## Section heading

                A paragraph with *emphasis*, **strong text**, `code`, and a [link](other.md#anchor) that
                runs over two lines.

                - first item
                - second item with **bold**
                  1. nested

                ```swift
                let value = 42
                ```


                """, place: "runs over"),
        Sample(
            name: "org", format: .org,
            section: """
                ** Section heading

                A paragraph with /emphasis/, *strong text*, ~code~, and a [[file:other.org::*Anchor][link]] that
                runs over two lines.

                - first item
                - second item with *bold*
                  1. nested

                #+BEGIN_SRC swift
                let value = 42
                #+END_SRC


                """, place: "runs over"),
        Sample(
            name: "org, notes", format: .org,
            section: """
                ** TODO Shopping [1/3] :home:food:
                :PROPERTIES:
                :ID:       3b6f0c2e-9a41-4d7b-8c15-2e7f4a9b6d10
                :END:
                Before Saturday, see [[id:3b6f0c2e-9a41-4d7b-8c15-2e7f4a9b6d10][the list]] and [[https://example.com/shop][the shop]], *not*
                later than /five/.

                - [ ] Milk, 2 l
                - [X] Bread
                  - [ ] the dark one
                - [ ] Größeres Glas

                | Item  | Price |
                |-------+-------|
                | Milk  |  1.20 |
                | Bread |  3.40 |


                """, place: "later than")
    ]
}
