import IntertextCode
import IntertextCore
import IntertextMarkdown
import IntertextOrg

/// Where a document ID goes in each format, and the edit that puts it there.
extension Workspace {
    /// Whether the file already has an ID carrier, usable or not: an `:ID:` property in the
    /// file-level drawer, an `id` key in the front matter, or a `intertext-id:` marker in a source
    /// code file's header. Plain text has none.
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
            case .text:
                return false
            case .code(let source, let language):
                guard let comment = language.comment else {
                    return false
                }
                return CodeHeader(source: source, comment: comment).marker != nil
        }
    }

    /// The edit that writes `id` into a file without an ID carrier: a new line in the existing
    /// drawer or front matter, a new drawer or front matter at the top of the file, or a
    /// `intertext-id:` marker after a code file's shebang and encoding lines, using the file's own
    /// line terminator. `nil` for plain text and for code in a language without comments.
    static func idInsertion(_ id: String, into tree: ParsedSyntaxTree) -> SourceEdit? {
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
            case .text:
                return nil
            case .code(let source, let language):
                return language.comment.map { CodeHeader(source: source, comment: $0).markerInsertion(id: id) }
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
    /// reusing that line's terminator, or, for the file's last line without one, the file's
    /// own line terminator.
    private static func line(_ text: String, after span: SourceSpan, in source: String) -> SourceEdit {
        let bytes = source.utf8.dropFirst(span.end.utf8Offset).prefix(2)
        guard let first = bytes.first else {
            return SourceEdit(range: SourceSpan(start: span.end, end: span.end), replacement: Self.newline(of: source) + text)
        }
        var terminator = "\n"
        if bytes.starts(with: [13, 10]) == true {
            terminator = "\r\n"
        }
        else if first == 13 {
            terminator = "\r"
        }
        let next = SourceLocation(utf8Offset: span.end.utf8Offset + terminator.utf8.count, line: span.end.line + 1, column: 1)
        return SourceEdit(range: SourceSpan(start: next, end: next), replacement: text + terminator)
    }

    /// Inserts `text` as a new line directly above the line `span` starts on.
    private static func line(_ text: String, above span: SourceSpan, in source: String) -> SourceEdit {
        // Only spaces can precede a block on its first line, so columns equal UTF-8 bytes here.
        let lineStart = SourceLocation(utf8Offset: span.start.utf8Offset - (span.start.column - 1), line: span.start.line, column: 1)
        return SourceEdit(range: SourceSpan(start: lineStart, end: lineStart), replacement: text + Self.newline(of: source))
    }

    /// Appends `text` at the end of the line containing `location`, before its terminator.
    private static func append(_ text: String, toLineAt location: SourceLocation, in source: String) -> SourceEdit {
        var scanner = SourceScanner(source)
        while scanner.location.utf8Offset < location.utf8Offset {
            scanner.advance()
        }
        scanner.advance(while: { $0.isLineTerminator == false })
        return SourceEdit(range: SourceSpan(start: scanner.location, end: scanner.location), replacement: text)
    }

    /// The edit that writes `id` for `element`; `nil` when it can't carry one or doesn't exist.
    /// org list items and blocks nested in list items can't carry an ID; neither can Markdown
    /// paragraphs inside list items, whose item does instead.
    static func idInsertion(_ id: String, for element: TargetElement, in tree: ParsedSyntaxTree) -> SourceEdit? {
        let span = element.span
        switch tree {
            case .org(let orgTree):
                guard element.isListItem == false else {
                    return nil
                }
                for node in orgTree.nodes {
                    switch node {
                        case .heading(let heading) where heading.span == span:
                            if let drawer = heading.propertyDrawer {
                                return Self.line(":ID: \(id)", after: drawer.beginSpan, in: orgTree.source)
                            }
                            let newline = Self.newline(of: orgTree.source)
                            return Self.line(":PROPERTIES:\(newline):ID: \(id)\(newline):END:", after: heading.planning?.span ?? heading.span, in: orgTree.source)
                        case .paragraph(let paragraph) where paragraph.span == span:
                            return Self.line("#+ATTR_INTERTEXT: :id \(id)", above: paragraph.span, in: orgTree.source)
                        case .list(let list) where list.span == span:
                            return Self.line("#+ATTR_INTERTEXT: :id \(id)", above: list.span, in: orgTree.source)
                        case .sourceBlock(let block) where block.span == span:
                            return Self.line("#+ATTR_INTERTEXT: :id \(id)", above: block.span, in: orgTree.source)
                        default:
                            continue
                    }
                }
                return nil
            case .markdown(let markdownTree):
                return Self.markdownIDInsertion(id, for: element, in: markdownTree.nodes, source: markdownTree.source, topLevel: true)
            case .text:
                return nil
            case .code:
                return nil
        }
    }

    /// A list nested in a list item can't take an ID line above it, since that line would
    /// become item text; its items can still take their own comments.
    private static func markdownIDInsertion(_ id: String, for element: TargetElement, in nodes: [MarkdownNode], source: String, topLevel: Bool) -> SourceEdit? {
        let span = element.span
        let comment = "<!-- id: \(id) -->"
        for node in nodes {
            switch node {
                case .heading(let heading) where heading.span == span && element.isListItem == false:
                    return SourceEdit(range: SourceSpan(start: heading.span.end, end: heading.span.end), replacement: " " + comment)
                case .paragraph(let paragraph) where paragraph.span == span && element.isListItem == false:
                    return SourceEdit(range: SourceSpan(start: paragraph.span.end, end: paragraph.span.end), replacement: " " + comment)
                case .fencedCodeBlock(let block) where block.span == span && element.isListItem == false:
                    return Self.line(comment, above: block.span, in: source)
                case .list(let list):
                    if list.span == span, topLevel == true, element.isListItem == false {
                        return Self.line(comment, above: list.span, in: source)
                    }
                    for item in list.items {
                        if item.span == span, element.isListItem == true {
                            return Self.append(" " + comment, toLineAt: item.span.start, in: source)
                        }
                        if let nested = Self.markdownIDInsertion(id, for: element, in: item.blocks.filter(Self.isList), source: source, topLevel: false) {
                            return nested
                        }
                    }
                default:
                    continue
            }
        }
        return nil
    }

    private static func isList(_ node: MarkdownNode) -> Bool {
        if case .list = node {
            return true
        }
        return false
    }

    /// The file's first line terminator, or `\n` when it has none.
    static func newline(of source: String) -> String {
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
