import SquidCore
import SquidMarkdown
import SquidOrg

/// Where a document ID goes in each format, and the edit that puts it there.
extension Workspace {
    /// Whether the file already has an ID carrier, usable or not: an `:ID:` property in the
    /// file-level drawer, or an `id` key in the front matter.
    static func hasIDCarrier(_ tree: ParsedSyntaxTree) -> Bool {
        switch tree {
            case .org(let orgTree):
                guard let drawer = Self.fileDrawer(orgTree) else {
                    return false
                }
                return drawer.properties.contains { $0.name.uppercased() == "ID" }
            case .markdown(let markdownTree):
                guard case .frontMatter(let frontMatter)? = markdownTree.nodes.first else {
                    return false
                }
                return frontMatter.entries.contains { $0.key.lowercased() == "id" }
        }
    }

    /// The edit that writes `id` into a file without an ID carrier: a new line in the existing
    /// drawer or front matter, or a new drawer or front matter at the top of the file, using
    /// the file's own line terminator.
    static func idInsertion(_ id: String, into tree: ParsedSyntaxTree) -> SourceEdit {
        switch tree {
            case .org(let orgTree):
                if let drawer = Self.fileDrawer(orgTree) {
                    return Self.line(":ID: \(id)", after: drawer.beginSpan, in: orgTree.source)
                }
                let newline = Self.newline(of: orgTree.source)
                return SourceEdit(range: SourceSpan(start: .start, end: .start), replacement: ":PROPERTIES:\(newline):ID: \(id)\(newline):END:\(newline)")
            case .markdown(let markdownTree):
                if case .frontMatter(let frontMatter)? = markdownTree.nodes.first {
                    return Self.line("id: \(id)", after: frontMatter.openingSpan, in: markdownTree.source)
                }
                let newline = Self.newline(of: markdownTree.source)
                return SourceEdit(range: SourceSpan(start: .start, end: .start), replacement: "---\(newline)id: \(id)\(newline)---\(newline)")
        }
    }

    private static func fileDrawer(_ tree: OrgSyntaxTree) -> OrgPropertyDrawer? {
        let firstContent = tree.nodes.first { node in
            if case .blank = node {
                return false
            }
            return true
        }
        guard case .propertyDrawer(let drawer)? = firstContent else {
            return nil
        }
        return drawer
    }

    /// Inserts `text` as a new line directly after the line whose content ends at `span.end`,
    /// reusing that line's terminator. The line always has one, because a closing line
    /// follows it.
    private static func line(_ text: String, after span: SourceSpan, in source: String) -> SourceEdit {
        let bytes = source.utf8.dropFirst(span.end.utf8Offset).prefix(2)
        var terminator = "\n"
        if bytes.starts(with: [13, 10]) == true {
            terminator = "\r\n"
        }
        else if bytes.first == 13 {
            terminator = "\r"
        }
        let next = SourceLocation(utf8Offset: span.end.utf8Offset + terminator.utf8.count, line: span.end.line + 1, column: 1)
        return SourceEdit(range: SourceSpan(start: next, end: next), replacement: text + terminator)
    }

    /// The file's first line terminator, or `\n` when it has none.
    private static func newline(of source: String) -> String {
        let bytes = source.utf8
        guard let index = bytes.firstIndex(where: { $0 == 10 || $0 == 13 }) else {
            return "\n"
        }
        if bytes[index] == 10 {
            return "\n"
        }
        if bytes.dropFirst(bytes.distance(from: bytes.startIndex, to: index) + 1).first == 10 {
            return "\r\n"
        }
        return "\r"
    }
}
