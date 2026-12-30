import IntertextCore
import IntertextIndex
import IntertextMarkdown
import IntertextNormalize
import IntertextOrg

/// Writes links so that the parser of their format reads them back. Everything it returns was
/// parsed once: a link that would mean something else, or nothing, isn't written at all.
struct LinkSyntax {
    let isOrg: Bool

    /// The text of a link or transclusion to `id`, or `nil` when the format has no way to write
    /// this label, such as one with `]]` in org.
    func text(id: String, label: String, kind: LinkKind, newline: String) -> String? {
        let destination = self.destination(id: id)
        let link: String
        if self.isOrg == true {
            link = label.isEmpty == true ? "[[\(destination)]]" : "[[\(destination)][\(label)]]"
        }
        else {
            link = "[\(label)](\(destination))"
        }
        guard let read = self.onlyLink(in: link), read.address == .id(id), read.kind == .link, read.span?.start == .start, read.span?.end.utf8Offset == link.utf8.count else {
            return nil
        }
        guard kind == .transclusion else {
            return link
        }
        let line = self.isOrg == true ? "#+TRANSCLUDE: \(link)" : "\(link) <!-- transclude -->"
        guard let read = self.onlyLink(in: line), read.address == .id(id), read.kind == .transclusion else {
            return nil
        }
        return line + newline
    }

    /// The destination that names `id`. A Markdown one with parentheses needs angle brackets.
    func destination(id: String) -> String {
        let destination = "id:\(id)"
        if self.isOrg == true {
            return OrgLinkEscape.escaped(destination)
        }
        return destination.contains(where: { $0 == "(" || $0 == ")" }) == true ? "<\(destination)>" : destination
    }

    /// Whether `destination` in a link is read as `path` with `anchor`.
    func reads(_ destination: String, as path: String, anchor: Anchor?) -> Bool {
        let link = self.isOrg == true ? "[[\(destination)]]" : "[x](\(destination))"
        return self.onlyLink(in: link)?.address == .path(path, anchor: anchor)
    }

    private func onlyLink(in text: String) -> DocumentLink? {
        let file = FileKey(root: "", path: "")
        var index = DocumentIndex()
        let document =
            self.isOrg == true
            ? Normalizer().normalize(org: OrgParser().syntaxTree(text)).document : Normalizer().normalize(markdown: MarkdownParser().syntaxTree(text)).document
        index.update(file: file, document: document)
        let links = index.links(from: file)
        return links.count == 1 ? links.first : nil
    }
}
